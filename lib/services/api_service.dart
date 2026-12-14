import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Error producido por la API (conexión, validación o servidor).
class ApiException implements Exception {
  ApiException(this.message, [this.statusCode]);

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Cliente HTTP único para comunicarse con la API del punto de venta.
///
/// La URL se puede fijar al compilar con
/// `flutter build apk --dart-define=API_URL=https://midominio.com/api`
/// o cambiar en tiempo de ejecución desde la pantalla de inicio de sesión
/// (botón «SERVIDOR»). La dirección elegida se guarda en el dispositivo.
///
/// Las compilaciones `release` usan la demo pública de [publicBaseUrl], de modo
/// que quien instala el APK puede entrar sin configurar nada. En desarrollo
/// (`debug`) se usa `localhost` en escritorio/web y `10.0.2.2` en el emulador de
/// Android (la dirección con la que el emulador ve la computadora host).
class ApiService {
  ApiService._();

  static final ApiService instance = ApiService._();

  /// Servidor de demostración incluido en las versiones publicadas.
  static const String publicBaseUrl =
      'https://punto-venta.punto-venta-api.workers.dev/api';

  static const String _envUrl = String.fromEnvironment('API_URL');
  static const String _prefsKey = 'api_base_url';

  /// URL guardada por la persona usuaria; tiene prioridad sobre la de compilación.
  static String? _savedUrl;

  /// URL de fábrica (la de `--dart-define`, la demo pública o la local).
  static String get defaultBaseUrl {
    final env = _envUrl.trim();
    if (env.isNotEmpty) return _normalizar(env);
    if (kReleaseMode) return publicBaseUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000/api';
    }
    return 'http://localhost:3000/api';
  }

  static String get baseUrl {
    final saved = _savedUrl?.trim();
    return saved != null && saved.isNotEmpty ? saved : defaultBaseUrl;
  }

  /// Carga la URL guardada. Debe llamarse una vez al arrancar la app.
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null && saved.trim().isNotEmpty) {
        _savedUrl = _normalizar(saved);
      }
    } catch (_) {
      // Sin almacenamiento disponible se usa la URL de fábrica.
    }
  }

  /// Devuelve un mensaje de error o `null` si la dirección es utilizable.
  static String? validarBaseUrl(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return 'Escribe la dirección del servidor.';
    final uri = Uri.tryParse(_normalizar(value));
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return 'Usa una dirección como https://midominio.com/api';
    }
    return null;
  }

  /// Guarda una nueva dirección del servidor para las próximas peticiones.
  static Future<void> setBaseUrl(String raw) async {
    final error = validarBaseUrl(raw);
    if (error != null) throw ApiException(error);
    final value = _normalizar(raw);
    _savedUrl = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, value);
    } catch (_) {
      // La URL queda activa en memoria aunque no se pueda persistir.
    }
  }

  /// Vuelve a la dirección de fábrica y borra la guardada.
  static Future<void> resetBaseUrl() async {
    _savedUrl = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {
      // Nada que borrar.
    }
  }

  static String _normalizar(String raw) {
    var value = raw.trim();
    if (!value.startsWith('http://') && !value.startsWith('https://')) {
      // En una red local se usa HTTP; en Internet, HTTPS por omisión.
      value = '${_esDestinoLocal(value) ? 'http' : 'https'}://$value';
    }
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    if (!value.endsWith('/api')) value = '$value/api';
    return value;
  }

  /// Indica si la dirección apunta a la propia máquina o a una red privada.
  static bool _esDestinoLocal(String raw) {
    final host = Uri.tryParse(raw.contains('://') ? raw : 'http://$raw')?.host
        .toLowerCase();
    if (host == null || host.isEmpty) return false;
    if (host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '::1' ||
        host == '10.0.2.2' ||
        host.endsWith('.local')) {
      return true;
    }
    if (host.startsWith('192.168.') || host.startsWith('10.')) return true;
    if (RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(host)) return true;
    return false;
  }

  static const Duration _timeout = Duration(seconds: 12);

  final http.Client _client = http.Client();

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);

  Map<String, dynamic> _map(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    throw ApiException(
      'La respuesta del servidor no tiene el formato esperado.',
    );
  }

  List<Map<String, dynamic>> _list(dynamic data) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);
    }
    throw ApiException(
      'La respuesta del servidor no tiene el formato esperado.',
    );
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8',
    };
    final encoded = body == null ? null : jsonEncode(body);

    try {
      late http.Response response;
      final uri = _uri(path, query);
      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers).timeout(_timeout);
        case 'POST':
          response = await _client
              .post(uri, headers: headers, body: encoded)
              .timeout(_timeout);
        case 'PUT':
          response = await _client
              .put(uri, headers: headers, body: encoded)
              .timeout(_timeout);
        case 'PATCH':
          response = await _client
              .patch(uri, headers: headers, body: encoded)
              .timeout(_timeout);
        case 'DELETE':
          response = await _client
              .delete(uri, headers: headers)
              .timeout(_timeout);
        default:
          throw ApiException('Método HTTP no soportado: $method');
      }

      final dynamic decoded = response.bodyBytes.isEmpty
          ? null
          : jsonDecode(utf8.decode(response.bodyBytes));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return decoded;
      }

      final mensaje = decoded is Map && decoded['error'] != null
          ? decoded['error'].toString()
          : 'Error ${response.statusCode} del servidor.';
      throw ApiException(mensaje, response.statusCode);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException(
        'El servidor no respondió a tiempo ($baseUrl). '
        'Revisa tu conexión a Internet o la dirección del servidor.',
      );
    } catch (_) {
      throw ApiException(
        'No se pudo conectar con el servidor ($baseUrl). '
        'Revisa tu conexión a Internet o cambia la dirección del servidor.',
      );
    }
  }

  /// Comprueba que la API responde.
  ///
  /// Sirve para validar una dirección antes de guardarla. Si se omite [url] se
  /// usa la dirección configurada actualmente.
  Future<Map<String, dynamic>> probarConexion({String? url}) async {
    final base = url == null || url.trim().isEmpty ? baseUrl : _normalizar(url);
    try {
      final response = await _client
          .get(
            Uri.parse('$base/health'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        throw ApiException(
          'El servidor respondió con el código ${response.statusCode}.',
          response.statusCode,
        );
      }
      final data = _map(jsonDecode(utf8.decode(response.bodyBytes)));
      if (data['ok'] != true) {
        throw ApiException(
          'La dirección responde, pero no es la API esperada.',
        );
      }
      return data;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException('El servidor no respondió a tiempo ($base).');
    } catch (_) {
      throw ApiException('No se pudo conectar con $base.');
    }
  }

  // ---------------------------------------------------------------------------
  // Autenticación
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> login(String usuario, String contrasena) async {
    final data = await _request(
      'POST',
      '/auth/login',
      body: {'usuario': usuario, 'contrasena': contrasena},
    );
    return _map(data);
  }

  /// Crea una cuenta nueva con rol USUARIO y devuelve el usuario creado.
  Future<Map<String, dynamic>> registrarUsuario({
    required String usuario,
    required String contrasena,
    required String nombreCompleto,
  }) async {
    final data = await _request(
      'POST',
      '/auth/registro',
      body: {
        'usuario': usuario,
        'contrasena': contrasena,
        'nombreCompleto': nombreCompleto,
      },
    );
    return _map(data);
  }

  // ---------------------------------------------------------------------------
  // Usuarios (solo superusuario)
  // ---------------------------------------------------------------------------
  Future<List<Map<String, dynamic>>> getUsuarios({
    required int solicitanteId,
  }) async {
    return _list(
      await _request(
        'GET',
        '/usuarios',
        query: {'solicitanteId': '$solicitanteId'},
      ),
    );
  }

  Future<Map<String, dynamic>> crearUsuario({
    required int solicitanteId,
    required String usuario,
    required String contrasena,
    required String nombreCompleto,
    required String rol,
  }) async {
    final data = await _request(
      'POST',
      '/usuarios',
      body: {
        'solicitanteId': solicitanteId,
        'usuario': usuario,
        'contrasena': contrasena,
        'nombreCompleto': nombreCompleto,
        'rol': rol,
      },
    );
    return _map(data);
  }

  // ---------------------------------------------------------------------------
  // Productos / inventario
  // ---------------------------------------------------------------------------
  Future<List<Map<String, dynamic>>> getProductos() async {
    return _list(await _request('GET', '/productos'));
  }

  Future<Map<String, dynamic>> crearProducto({
    required String nombre,
    required String marca,
    required int stockMinimo,
    required int stockMaximo,
    required int cantidadInicial,
    required double precio,
    required String descripcion,
  }) async {
    final data = await _request(
      'POST',
      '/productos',
      body: {
        'nombre': nombre,
        'marca': marca,
        'stockMinimo': stockMinimo,
        'stockMaximo': stockMaximo,
        'cantidadInicial': cantidadInicial,
        'precio': precio,
        'descripcion': descripcion,
      },
    );
    return _map(data);
  }

  Future<Map<String, dynamic>> actualizarStockMinimo(
    int productoId,
    int stockMinimo,
  ) async {
    final data = await _request(
      'PATCH',
      '/productos/$productoId/stock-minimo',
      body: {'stockMinimo': stockMinimo},
    );
    return _map(data);
  }

  Future<Map<String, dynamic>> darDeBaja({
    required int productoId,
    required int cantidad,
    required String tipo,
    required int usuarioId,
  }) async {
    final data = await _request(
      'POST',
      '/productos/$productoId/baja',
      body: {'cantidad': cantidad, 'tipo': tipo, 'usuarioId': usuarioId},
    );
    return _map(data);
  }

  Future<Map<String, dynamic>> darDeBajaTemporal(
    int productoId,
    int usuarioId,
  ) async {
    final data = await _request(
      'POST',
      '/productos/$productoId/baja-temporal',
      body: {'usuarioId': usuarioId},
    );
    return _map(data);
  }

  Future<Map<String, dynamic>> reactivarProducto(int productoId) async {
    final data = await _request('POST', '/productos/$productoId/reactivar');
    return _map(data);
  }

  Future<void> eliminarProducto(int productoId) async {
    await _request('DELETE', '/productos/$productoId');
  }

  // ---------------------------------------------------------------------------
  // Proveedores
  // ---------------------------------------------------------------------------
  Future<List<Map<String, dynamic>>> getProveedores() async {
    return _list(await _request('GET', '/proveedores'));
  }

  Future<Map<String, dynamic>> crearProveedor(String nombre) async {
    final data = await _request(
      'POST',
      '/proveedores',
      body: {'nombre': nombre},
    );
    return _map(data);
  }

  Future<void> eliminarProveedor(int proveedorId) async {
    await _request('DELETE', '/proveedores/$proveedorId');
  }

  // ---------------------------------------------------------------------------
  // Surtidos (compras a proveedores)
  // ---------------------------------------------------------------------------
  Future<List<Map<String, dynamic>>> getSurtidos() async {
    return _list(await _request('GET', '/surtidos'));
  }

  Future<Map<String, dynamic>> crearSurtido({
    required int proveedorId,
    required int usuarioId,
    required int metodoPagoId,
    required double total,
    required List<Map<String, dynamic>> lineas,
  }) async {
    final data = await _request(
      'POST',
      '/surtidos',
      body: {
        'proveedorId': proveedorId,
        'usuarioId': usuarioId,
        'metodoPagoId': metodoPagoId,
        'total': total,
        'lineas': lineas,
      },
    );
    return _map(data);
  }

  Future<Map<String, dynamic>> actualizarSurtido({
    required int surtidoId,
    required int proveedorId,
    required double total,
    required List<Map<String, dynamic>> lineas,
  }) async {
    final data = await _request(
      'PUT',
      '/surtidos/$surtidoId',
      body: {'proveedorId': proveedorId, 'total': total, 'lineas': lineas},
    );
    return _map(data);
  }

  // ---------------------------------------------------------------------------
  // Ventas
  // ---------------------------------------------------------------------------
  /// Consulta ventas con filtros opcionales.
  ///
  /// [fecha] fuerza un solo día; si se omite se usa el rango [desde]–[hasta].
  /// [texto] busca por folio, producto, usuario o medio de pago, [medio] por
  /// nombre exacto y [estado] acepta `COMPLETADA`, `CON_DEVOLUCION`,
  /// `CANCELADA` o `TODAS`.
  Future<List<Map<String, dynamic>>> getVentas({
    String? fecha,
    String? desde,
    String? hasta,
    String? texto,
    String? medio,
    int? metodoPagoId,
    String? estado,
    int? limite,
  }) async {
    final query = <String, String>{
      'fecha': ?fecha,
      if (fecha == null && desde != null) 'desde': desde,
      if (fecha == null && hasta != null) 'hasta': hasta,
      if (texto != null && texto.trim().isNotEmpty) 'texto': texto.trim(),
      if (medio != null && medio.trim().isNotEmpty) 'medio': medio.trim(),
      if (metodoPagoId != null) 'metodoPagoId': '$metodoPagoId',
      if (estado != null && estado.trim().isNotEmpty) 'estado': estado.trim(),
      if (limite != null) 'limite': '$limite',
    };
    return _list(
      await _request('GET', '/ventas', query: query.isEmpty ? null : query),
    );
  }

  /// Consulta una venta con su estado y las cantidades ya devueltas.
  Future<Map<String, dynamic>> getVenta(int ventaId) async {
    return _map(await _request('GET', '/ventas/$ventaId'));
  }

  /// Devuelve parcialmente una venta. La API responde con la venta
  /// actualizada y el movimiento negativo que se registró en el corte.
  Future<Map<String, dynamic>> devolverVenta({
    required int ventaId,
    required int usuarioId,
    required String motivo,
    required List<Map<String, dynamic>> lineas,
  }) async {
    final data = await _request(
      'POST',
      '/ventas/$ventaId/devolucion',
      body: {'usuarioId': usuarioId, 'motivo': motivo, 'lineas': lineas},
    );
    return _map(data);
  }

  /// Cancela el resto de una venta y devuelve el inventario a la tienda.
  Future<Map<String, dynamic>> cancelarVenta({
    required int ventaId,
    required int usuarioId,
    required String motivo,
  }) async {
    final data = await _request(
      'POST',
      '/ventas/$ventaId/cancelar',
      body: {'usuarioId': usuarioId, 'motivo': motivo},
    );
    return _map(data);
  }

  Future<Map<String, dynamic>> crearVenta({
    required int usuarioId,
    required int metodoPagoId,
    required List<Map<String, dynamic>> lineas,
  }) async {
    final data = await _request(
      'POST',
      '/ventas',
      body: {
        'usuarioId': usuarioId,
        'metodoPagoId': metodoPagoId,
        'lineas': lineas,
      },
    );
    return _map(data);
  }

  // ---------------------------------------------------------------------------
  // Caja
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> getCaja(int usuarioId) async {
    final data = await _request(
      'GET',
      '/caja/actual',
      query: {'usuarioId': '$usuarioId'},
    );
    return _map(data);
  }

  Future<Map<String, dynamic>> actualizarFondo(
    int usuarioId,
    double fondoInicial,
  ) async {
    final data = await _request(
      'PATCH',
      '/caja/fondo',
      body: {'usuarioId': usuarioId, 'fondoInicial': fondoInicial},
    );
    return _map(data);
  }

  Future<Map<String, dynamic>> registrarPagoCaja({
    required int usuarioId,
    required int metodoPagoId,
    required double total,
    double? recibido,
    String? referencia,
    bool esCredito = false,
  }) async {
    final data = await _request(
      'POST',
      '/caja/pagos',
      body: {
        'usuarioId': usuarioId,
        'metodoPagoId': metodoPagoId,
        'total': total,
        'recibido': recibido,
        'referencia': referencia,
        'esCredito': esCredito,
      },
    );
    return _map(data);
  }

  Future<Map<String, dynamic>> cerrarCorte({
    required int usuarioId,
    required double efectivoContado,
  }) async {
    final data = await _request(
      'POST',
      '/caja/cerrar',
      body: {'usuarioId': usuarioId, 'efectivoContado': efectivoContado},
    );
    return _map(data);
  }

  // ---------------------------------------------------------------------------
  // Historial de cortes
  // ---------------------------------------------------------------------------
  Future<List<Map<String, dynamic>>> getCortes({int limite = 60}) async {
    return _list(
      await _request('GET', '/cortes', query: {'limite': '$limite'}),
    );
  }

  Future<Map<String, dynamic>> getCorte(int corteId) async {
    return _map(await _request('GET', '/cortes/$corteId'));
  }

  // ---------------------------------------------------------------------------
  // Reportes
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> getReporte({
    required String periodo,
    int? anio,
  }) async {
    final data = await _request(
      'GET',
      '/reportes',
      query: {'periodo': periodo, if (anio != null) 'anio': '$anio'},
    );
    return _map(data);
  }
}

/// Convierte el nombre del medio de pago al ID de la tabla Metodo_Pago.
int metodoPagoIdDesdeNombre(String medio) {
  switch (medio.trim().toUpperCase()) {
    case 'EFECTIVO':
      return 1;
    case 'TARJETA':
      return 2;
    case 'CARTERA DIGITAL':
      return 3;
    case 'TRANSFERENCIA':
      return 4;
    default:
      return 1;
  }
}
