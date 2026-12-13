import 'package:flutter/material.dart';

import '../data/usuarios.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';
import 'registro_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  /// Crea el estado de la pantalla de inicio de sesión.
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usuario = TextEditingController();
  final _contrasena = TextEditingController();

  String? _error;
  bool _cargando = false;

  /// Libera los controladores de texto al cerrar la pantalla.
  @override
  void dispose() {
    _usuario.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  /// Valida las credenciales contra la API y abre el menú principal.
  Future<void> _entrar() async {
    if (_cargando) return;
    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final autenticado = await autenticar(_usuario.text, _contrasena.text);
      if (autenticado == null) {
        setState(() => _error = 'Usuario o contraseña incorrectos');
        return;
      }

      Sesion.iniciar(autenticado);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => HomeScreen(usuario: autenticado)),
      );
    } on ApiException catch (error) {
      setState(
        () => _error = error.statusCode == 401
            ? 'Usuario o contraseña incorrectos'
            : error.message,
      );
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// Permite cambiar la dirección de la API sin recompilar la app.
  Future<void> _configurarServidor() async {
    final controller = TextEditingController(text: ApiService.baseUrl);
    String? error;
    String? exito;
    bool probando = false;
    final guardado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> probar() async {
              final mensaje = ApiService.validarBaseUrl(controller.text);
              if (mensaje != null) {
                setDialogState(() {
                  error = mensaje;
                  exito = null;
                });
                return;
              }
              setDialogState(() {
                probando = true;
                error = null;
                exito = null;
              });
              try {
                await ApiService.instance.probarConexion(url: controller.text);
                if (!dialogContext.mounted) return;
                setDialogState(
                  () => exito = 'El servidor respondió correctamente.',
                );
              } on ApiException catch (fallo) {
                if (!dialogContext.mounted) return;
                setDialogState(() => error = fallo.message);
              } finally {
                if (dialogContext.mounted) {
                  setDialogState(() => probando = false);
                }
              }
            }

            return AlertDialog(
              title: const Text('Servidor de la API'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Dirección del servidor. Ejemplo público: '
                    'https://midominio.com/api',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'URL de la API',
                      hintText: 'https://midominio.com/api',
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      error!,
                      style: const TextStyle(
                        color: AppColors.coral,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  if (exito != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      exito!,
                      style: const TextStyle(
                        color: AppColors.blueLight,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: probando ? null : probar,
                    icon: probando
                        ? const SizedBox(
                            height: 14,
                            width: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wifi_tethering, size: 16),
                    label: Text(probando ? 'PROBANDO…' : 'PROBAR CONEXIÓN'),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    await ApiService.resetBaseUrl();
                    if (!dialogContext.mounted) return;
                    Navigator.of(dialogContext).pop(true);
                  },
                  child: const Text('RESTABLECER'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('CANCELAR'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final mensaje = ApiService.validarBaseUrl(controller.text);
                    if (mensaje != null) {
                      setDialogState(() => error = mensaje);
                      return;
                    }
                    await ApiService.setBaseUrl(controller.text);
                    if (!dialogContext.mounted) return;
                    Navigator.of(dialogContext).pop(true);
                  },
                  child: const Text('GUARDAR'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
    if (guardado == true && mounted) {
      setState(() => _error = null);
    }
  }

  /// Construye el formulario de inicio de sesión.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              const Text(
                'INICIO DE SESIÓN',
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
                'PORFAVOR  IDENTIFÍQUESE',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.blueLight,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 48),
              _DarkField(
                controller: _usuario,
                label: 'USUARIO',
                icon: Icons.person_outline,
              ),
              const SizedBox(height: 20),
              _DarkField(
                controller: _contrasena,
                label: 'CONTRASEÑA',
                icon: Icons.lock_outline,
                obscureText: true,
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Row(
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _cargando ? null : _configurarServidor,
                    icon: const Icon(
                      Icons.dns_outlined,
                      size: 16,
                      color: AppColors.blueLight,
                    ),
                    label: const Text(
                      'CAMBIAR SERVIDOR',
                      style: TextStyle(
                        color: AppColors.blueLight,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 48),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'SALIR',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _cargando ? null : _entrar,
                      child: _cargando
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : const Text('ENTRAR'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextButton.icon(
                onPressed: _cargando
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const RegistroScreen(),
                        ),
                      ),
                icon: const Icon(
                  Icons.person_add_alt_1_outlined,
                  size: 18,
                  color: AppColors.blueLight,
                ),
                label: const Text(
                  'CREAR CUENTA NUEVA',
                  style: TextStyle(
                    color: AppColors.blueLight,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: _cargando ? null : _configurarServidor,
                icon: const Icon(
                  Icons.dns_outlined,
                  size: 16,
                  color: AppColors.blueLight,
                ),
                label: Text(
                  'SERVIDOR: ${ApiService.baseUrl}',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.blueLight,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Text(
                'Toca la dirección para cambiarla si el servidor no responde.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DarkField extends StatelessWidget {
  const _DarkField({
    required this.controller,
    required this.label,
    required this.icon,
    this.obscureText = false,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscureText;

  /// Construye un campo de texto oscuro con ícono y estilo del login.
  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppColors.blueLight),
        prefixIcon: Icon(icon, color: AppColors.blueLight),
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
