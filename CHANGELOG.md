# Changelog

Todas las versiones notables de Punto de Venta. El formato sigue
[Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y el proyecto usa
versionado semántico.

## [1.2.0+6] — 2026-12-13

### Añadido
- **Filtros y búsqueda de ventas.** La pantalla de ventas permite buscar por
  folio, producto, usuario o medio de pago, y filtrar por periodo (hoy, 7 días,
  mes, todo o rango personalizado), medio de pago y estado (completada, con
  devolución o cancelada). El resumen muestra cantidad, total vendido, devuelto
  y neto cobrado.
- **Reimpresión de tickets.** Cada venta del historial y cada movimiento de un
  corte cerrado se pueden reimprimir en formato de 80 mm con folio, fecha,
  medio de pago, productos y total.
- **Devoluciones parciales y cancelaciones.** Una venta puede devolver piezas
  concretas o cancelarse por completo indicando un motivo. El movimiento se
  guarda como una venta negativa ligada a la original, regresa el stock al
  inventario y se refleja en el corte abierto sin modificar los cortes cerrados.
- **Búsqueda en cortes anteriores.** El historial de cortes se puede filtrar
  por número de corte, fecha o usuario.
- Endpoints `GET /api/ventas/:id`, `POST /api/ventas/:id/devolucion` y
  `POST /api/ventas/:id/cancelar`, tanto en la API local como en el Worker.
- Columnas `ID_Venta_Origen` y `Motivo` en `Venta`, con migración automática
  para bases existentes.
- Pruebas de modelo para estados, piezas disponibles y filtros de ventas, y
  escenarios de devolución/cancelación en la prueba de humo del Worker.

## [1.1.0+5] — 2026-12-13

### Añadido
- **Registro de cuentas desde el inicio de sesión.** La pantalla de acceso ahora
  tiene **CREAR CUENTA NUEVA**; la cuenta nace con rol `USUARIO`, valida usuario
  y contraseña y entra directo a la app.
- **Cortes anteriores.** Nuevo módulo con la lista de cortes cerrados, resumen de
  ventas, surtidos, saldo y arqueo, y el detalle de cada venta con productos,
  cantidades y precios.
- **Reporte PDF por corte.** Cada corte se puede descargar como PDF con resumen,
  ventas por medio de pago, arqueo y todas sus ventas.
- Endpoints `POST /api/auth/registro`, `GET /api/cortes` y
  `GET /api/cortes/:id` en la API local (Node) y en el Worker.
- La demo pública siembra dos cortes cerrados de ejemplo para mostrar el
  historial desde el primer uso.
- Pruebas de modelo para el historial y ampliación de la prueba de humo.

### Cambiado
- El permiso **CORTES ANTERIORES** está disponible para todos los roles.
- El historial ordena los cortes por fecha de apertura (el más reciente primero).

## [1.0.3+4] — 2026-12-07

### Añadido
- Despliegue de la API en Oracle Cloud *Always Free* con Docker, Caddy (HTTPS
  automático) y volumen persistente (`deploy/oracle/`), para que la app funcione
  sin encender una computadora.
- Modo demostración público (`DEMO_MODE=true`): cuentas `demo` y `demo.caja`,
  administración de usuarios bloqueada y límite de intentos de login por IP.
- Botón **PROBAR CONEXIÓN** en el diálogo del servidor.
- Las versiones publicadas traen la dirección de la demo pública incluida.

### Cambiado
- Las direcciones sin esquema usan `https://` para Internet y `http://` solo en
  `localhost` o redes privadas.
- Los mensajes de error de conexión explican cómo revisar la red o cambiar de
  servidor, sin asumir que la API corre en la misma computadora.

## [1.0.2+3] — 2026-12-07

### Cambiado
- Identificador de la app: `mx.utng.puntodeventa` (antes `com.example.punto_de_venta`).
- Fuente **Roboto** (Apache 2.0) en lugar de Arial, que no es redistribuible.
- Icono propio en Android y web, en lugar del logo de Flutter.

### Añadido
- La dirección del servidor se puede editar desde el inicio de sesión y queda
  guardada en el dispositivo (`shared_preferences`).
- Metadatos de tienda (`fastlane/metadata/android/`) y este changelog.
- Licencia GPL-3.0-or-later y avisos de terceros.

### Corregido
- Las compilaciones `release` ya no fallan cuando no existe
  `android/key.properties`; en ese caso usan la firma de depuración, lo que
  permite compilar en CI y F-Droid.
- README sin marcadores de conflicto de merge.
- `.gitignore` cubre `key.properties`, `*.jks`, `*.keystore` y `dist/`; el APK
  deja de versionarse en git.

## [1.0.1+2] — 2026-12-06

### Añadido
- APK firmado y web estática para GitHub Pages.
- Textos de ayuda en Corte de Caja, Pagos y Nueva Venta.
- Pruebas de usabilidad con 20 usuarios (datos simulados de ejemplo).

## [1.0.0] — 2026-11

### Añadido
- Inventario, ventas, pagos, proveedores, reportes y corte de caja.
- API REST con SQLite (`server/`) y usuarios por rol.
