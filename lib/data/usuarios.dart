import '../services/api_service.dart';

/// Roles disponibles para iniciar sesión en el sistema.
enum Rol {
  administrador,
  superusuario,
  usuario,
}

/// Secciones (opciones) del programa que pueden ser restringidas por rol.
enum Permiso {
  inventario,
  ventas,
  corteCaja,
  cortes,
  proveedores,
  reportes,
  pagos,
  usuarios,
}

/// Nombre del rol usado en la tabla `Usuario`.
String rolApi(Rol rol) => switch (rol) {
      Rol.administrador => 'ADMINISTRADOR',
      Rol.superusuario => 'SUPERUSUARIO',
      Rol.usuario => 'USUARIO',
    };

class Usuario {
  const Usuario({
    this.id = 0,
    required this.usuario,
    required this.contrasena,
    required this.rol,
    this.nombreCompleto = '',
  });

  /// Identificador del usuario en la tabla Usuario.
  final int id;
  final String usuario;
  final String contrasena;
  final String nombreCompleto;
  final Rol rol;

  /// Devuelve el nombre del rol listo para mostrarse en pantalla.
  String get etiquetaRol => switch (rol) {
        Rol.administrador => 'ADMINISTRADOR',
        Rol.superusuario => 'SUPERUSUARIO',
        Rol.usuario => 'USUARIO',
      };

  /// Indica si el usuario tiene rol de administrador.
  bool get esAdministrador => rol == Rol.administrador;

  /// Indica si el usuario tiene rol de superusuario.
  bool get esSuperusuario => rol == Rol.superusuario;

  /// Indica si el usuario tiene rol de usuario normal.
  bool get esUsuarioNormal => rol == Rol.usuario;

  /// Determina si el usuario puede acceder a una sección del programa.
  ///
  /// - Superusuario: todas las funciones del programa.
  /// - Administrador: todas las opciones excepto la creación de reportes
  ///   y la administración de usuarios.
  /// - Usuario normal: solo los pagos y el corte de caja.
  bool puedeAcceder(Permiso permiso) {
    // El historial de cortes es de solo lectura y está disponible para todos.
    if (permiso == Permiso.cortes) return true;
    // Solo el superusuario puede agregar/administrar usuarios.
    if (permiso == Permiso.usuarios) return esSuperusuario;
    if (esSuperusuario) return true;
    if (esAdministrador) return permiso != Permiso.reportes;
    return permiso == Permiso.pagos || permiso == Permiso.corteCaja;
  }

  factory Usuario.fromJson(Map<String, dynamic> json) {
    return Usuario(
      id: (json['id'] as num?)?.toInt() ?? 0,
      usuario: json['usuario']?.toString() ?? '',
      contrasena: '',
      nombreCompleto: json['nombreCompleto']?.toString() ?? '',
      rol: _rolDesde(json['rol']?.toString()),
    );
  }
}

Rol _rolDesde(String? valor) {
  switch ((valor ?? '').trim().toUpperCase()) {
    case 'ADMINISTRADOR':
      return Rol.administrador;
    case 'SUPERUSUARIO':
      return Rol.superusuario;
    default:
      return Rol.usuario;
  }
}

/// Guarda el usuario autenticado durante la sesión actual.
class Sesion {
  Sesion._();

  static Usuario? usuarioActual;

  static int get usuarioId => usuarioActual?.id ?? 1;

  static void iniciar(Usuario usuario) {
    usuarioActual = usuario;
  }

  static void cerrar() {
    usuarioActual = null;
  }
}

/// Valida las credenciales contra la API y devuelve el usuario autenticado.
///
/// Lanza [ApiException] si la API no responde o las credenciales son
/// incorrectas (código 401).
Future<Usuario?> autenticar(String usuario, String contrasena) async {
  final data = await ApiService.instance.login(usuario.trim(), contrasena);
  return Usuario.fromJson(data);
}
