# Punto de Venta — Inventario y caja

Aplicación Flutter para pequeños comercios: control de inventario, ventas, cobros,
proveedores, reportes, corte de caja e historial de cortes con reporte PDF. Los
datos viven en una base SQLite administrada por una API REST incluida en
`server/`.

La API puede correr en tu computadora o en un servidor público con HTTPS. Con la
API desplegada, cualquier persona puede entrar desde cualquier red sin encender
nada. La opción recomendada es **Cloudflare Workers + D1** (gratis, sin tarjeta):
la guía y el script de despliegue están en
[cloudflare/README.md](cloudflare/README.md). También queda la alternativa de una
VM con Docker en [deploy/oracle/README.md](deploy/oracle/README.md).

- **Versión:** 1.2.0+6
- **Paquete Android:** `mx.utng.puntodeventa`
- **Licencia:** GPL-3.0-or-later (ver [LICENSE](LICENSE))
- **Plataformas:** Android (principal), web y escritorio

> **Modo demostración.** El servidor puede arrancar con `DEMO_MODE=true` para
> publicar una demo abierta: crea las cuentas `demo` y `demo.caja`, permite crear
> cuentas nuevas con rol `USUARIO`, bloquea la administración de usuarios y limita
> los intentos de acceso y de registro. En ese modo no se crean las cuentas
> `admin`, `super`, `user` ni las simuladas.

## Contenido

- [Usar la demo publicada](#usar-la-demo-publicada)
- [Requisitos](#requisitos)
- [Levantar la API](#1-levantar-la-api)
- [Ejecutar la app](#2-ejecutar-la-app)
- [Elegir el servidor desde la app](#3-elegir-el-servidor-desde-la-app)
- [Endpoints principales](#4-endpoints-principales)
- [Compilar y firmar](#5-compilar-y-firmar)
- [Pruebas](#6-pruevas)
- [Mejoras del módulo de ventas](#mejoras-del-módulo-de-ventas)
- [Publicación](#7-publicación)
- [Capturas](#capturas)

## Usar la demo publicada

Si solo quieres probar la app, no necesitas instalar Node ni encender la API:

- **API de demostración:** <https://punto-venta.punto-venta-api.workers.dev/api>
- **Cuentas:** `demo` / `demo123` (administrador) y `demo.caja` / `demo123`
  (cajero). También puedes crear tu propia cuenta con **CREAR CUENTA NUEVA**.
- **Historial de cortes:** la demo incluye dos cortes cerrados de ejemplo para
  probar **CORTES ANTERIORES** y la descarga del PDF.

1. Descarga el APK desde **Releases** e instálalo.
2. Entra con `demo` / `demo123`.
3. Si la dirección del servidor cambia, toca **«SERVIDOR: …»** en el inicio de
   sesión y escribe la nueva URL (`https://…/api`).

El APK publicado trae la dirección de la demo incluida, así que funciona en Wi-Fi
o datos móviles desde cualquier lugar sin configurar nada.

## Requisitos

- Flutter 3.47 o superior (Dart 3.13).
- Android SDK 36 para compilar el APK.
- Node.js 24 o superior para la API (usa el módulo integrado `node:sqlite`,
  sin dependencias npm).

## 1. Levantar la API

```bash
cd server
npm start
```

La API queda en `http://localhost:3000/api` y crea `server/punto_venta.db` con
usuarios, métodos de pago, proveedores y productos de ejemplo.

Variables de entorno:

| Variable | Por omisión | Uso |
| --- | --- | --- |
| `PORT` | `3000` | Puerto HTTP |
| `DB_PATH` | `server/punto_venta.db` | Ruta de la base SQLite |
| `DEMO_MODE` | desactivado | `true` para demo pública |
| `DEMO_PASSWORD` | `demo123` | Contraseña de `demo` y `demo.caja` |

```bash
# Demo pública en local
DEMO_MODE=true DEMO_PASSWORD=mi-clave npm start
```

Esquema (según `docs/Modelado_BD_Sistema_Gestion_Inventario.docx`):

| Tabla | Uso en la app |
| --- | --- |
| `Usuario` | Inicio de sesión y roles |
| `Metodo_Pago` | Efectivo, tarjeta, cartera digital y transferencia |
| `Proveedor` | Marcas y proveedores del inventario |
| `Producto` | Inventario, precios, existencias y stock mínimo |
| `Venta` + `Detalle_Venta` | Ventas y productos vendidos |
| `Surtido` + `Detalle_Surtido` | Compras a proveedores |
| `Baja_Producto` | Bajas parciales, totales y temporales |
| `Corte_Caja` | Apertura, cierre y totales del turno |

Usuarios de demostración en local (`DEMO_MODE` desactivado):

| Usuario | Contraseña | Rol |
| --- | --- | --- |
| `admin` | `admin` | Administrador |
| `super` | `super` | Superusuario |
| `user` | `user` | Usuario |

Usuarios **simulados** (datos de ejemplo, sin información personal real):

| Usuario | Contraseña | Rol |
| --- | --- | --- |
| `simulado.caja` | `simulado123` | Usuario |
| `simulado.admin` | `simulado123` | Administrador |
| `simulado.super` | `simulado123` | Superusuario |

Con `DEMO_MODE=true` solo existen estas cuentas:

| Usuario | Contraseña | Rol |
| --- | --- | --- |
| `demo` | `DEMO_PASSWORD` (por omisión `demo123`) | Administrador |
| `demo.caja` | `DEMO_PASSWORD` | Usuario |

Cambia estas contraseñas antes de usar la app con datos reales. Para reiniciar
la base, detén la API, borra `server/punto_venta.db` y vuelve a iniciarla.

### API pública 24/7

Para que la app funcione sin encender tu computadora, publica `cloudflare/` en
**Cloudflare Workers + D1**. Es gratis, no pide tarjeta y no hay que mantener una
máquina encendida. La guía completa está en
[cloudflare/README.md](cloudflare/README.md); el camino corto es:

```powershell
cd cloudflare
powershell -ExecutionPolicy Bypass -File .\desplegar.ps1
```

El script inicia sesión, crea la base, publica la API y te devuelve la URL
`https://...workers.dev/api`. Si prefieres una VM propia con Docker y HTTPS,
sigue [deploy/oracle](deploy/oracle/README.md).

## 2. Ejecutar la app

```bash
flutter pub get
flutter run
```

La URL de la API se elige automáticamente:

- Escritorio, web o iOS: `http://localhost:3000/api`.
- Emulador de Android: `http://10.0.2.2:3000/api`.
- Dispositivo físico: usa la IP de la computadora que corre la API
  (`http://192.168.1.10:3000/api`). Ambos dispositivos deben estar en la misma red.

También puedes fijarla al compilar:

```bash
flutter run --dart-define=API_URL=http://192.168.1.10:3000/api
flutter build apk --release --dart-define=API_URL=https://TU_DOMINIO/api
```

Si escribes una dirección sin `http://` o `https://`, la app usa `https://` para
Internet y `http://` solo para `localhost` o direcciones de red privada.

## 3. Elegir el servidor desde la app

En la pantalla de inicio de sesión, toca la línea **«SERVIDOR: …»** para abrir el
diálogo donde puedes escribir la dirección de la API, probarla con **«PROBAR
CONEXIÓN»**, guardarla o restablecer la de fábrica. La dirección se conserva en el
dispositivo, así que un APK publicado sirve en cualquier red sin recompilar.

## 4. Endpoints principales

| Método | Ruta | Descripción |
| --- | --- | --- |
| `POST` | `/api/auth/login` | Iniciar sesión |
| `POST` | `/api/auth/registro` | Crear cuenta nueva (`USUARIO`) |
| `GET/POST` | `/api/productos` | Listar/crear productos |
| `PATCH` | `/api/productos/:id/stock-minimo` | Cambiar stock mínimo |
| `POST` | `/api/productos/:id/baja` | Baja parcial o total |
| `POST` | `/api/productos/:id/baja-temporal` | Baja temporal |
| `POST` | `/api/productos/:id/reactivar` | Reactivar producto |
| `DELETE` | `/api/productos/:id` | Baja permanente |
| `GET/POST` | `/api/proveedores` | Listar/crear proveedores |
| `DELETE` | `/api/proveedores/:id` | Eliminar proveedor |
| `GET/POST` | `/api/surtidos` | Listar/registrar compras |
| `PUT` | `/api/surtidos/:id` | Editar compra |
| `GET/POST` | `/api/ventas` | Historial filtrado/registrar venta |
| `GET` | `/api/ventas/:id` | Venta con estado y piezas devueltas |
| `POST` | `/api/ventas/:id/devolucion` | Devolución parcial con motivo |
| `POST` | `/api/ventas/:id/cancelar` | Cancelar el saldo de una venta |
| `GET` | `/api/caja/actual` | Estado del turno |
| `PATCH` | `/api/caja/fondo` | Cambiar fondo inicial |
| `POST` | `/api/caja/pagos` | Pago suelto |
| `POST` | `/api/caja/cerrar` | Cerrar corte |
| `GET` | `/api/cortes` | Cortes cerrados (historial) |
| `GET` | `/api/cortes/:id` | Corte con sus ventas y productos |
| `GET` | `/api/reportes?periodo=NOVIEMBRE` | Reporte mensual |

## 5. Compilar y firmar

```bash
flutter analyze
flutter test
flutter build apk --release
```

Salida: `build/app/outputs/flutter-apk/app-release.apk`.

La firma se toma de `android/key.properties` (ignorado por git). Si ese archivo
no existe —por ejemplo en CI, F-Droid o un clon limpio— el build usa la firma de
depuración y **compila igualmente**. Para distribución:

```properties
# android/key.properties
storePassword=...
keyPassword=...
keyAlias=upload
storeFile=C:/ruta/segura/upload-keystore.jks
```

Genera el keystore fuera del repositorio:

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias upload
```

**Respalda el keystore y sus contraseñas.** Sin él no podrás actualizar el APK
publicado. No lo subas a git ni a servicios públicos.

## 6. Pruebas

```bash
flutter analyze
flutter test
```

Las pruebas de widget cubren el arranque y la pantalla de inicio de sesión; las
pruebas de modelo cubren la lectura del historial de cortes (totales, arqueo y
ventas con productos), los estados de venta (completada, con devolución y
cancelada), los filtros por periodo y la generación del PDF de reimpresión.
`docs/evidencias/compilacion.txt` conserva una salida de referencia.

## Mejoras del módulo de ventas

La versión 1.2.0+6 agrega tres mejoras al módulo de ventas: **filtros y búsqueda**,
**reimpresión de tickets** y **devoluciones y cancelaciones**. A continuación se
responde la rúbrica de evaluación de la nueva funcionalidad.

### 1. Necesidad u oportunidad de mejora

El propósito de la aplicación es ser un punto de venta para pequeños comercios:
controlar inventario, registrar cobros y llevar el corte de caja. Antes de esta
mejora, el menú de ventas solo listaba las ventas del día en orden descendente,
sin posibilidad de buscar, reimprimir un comprobante ni corregir una operación
errónea. Esto genera tres problemas concretos en la operación diaria:

1. **No se puede localizar rápido una operación.** El cajero debe revisar toda
   la lista para responder «¿qué se vendió?», «¿cuánto se cobró?» o «¿quién lo
   atendió?» en una fecha determinada.
2. **No se puede entregar un comprobante sin volver a cobrar.** Si el cliente
   pierde su ticket, no hay forma de reimprimirlo sin registrar una venta nueva,
   lo que desajusta el corte de caja.
3. **No se puede corregir errores sin romper la contabilidad.** Una devolución
   o cancelación no tiene dónde registrarse; modificar la base de datos a mano
   borra el historial y deja de ser auditable.

Esta necesidad es congruente con el propósito de la app, porque una caja que no
permite buscar, reimprimir ni corregir operaciones no es confiable para un
pequeño comercio.

### 2. Beneficio para el usuario

- **Ahorro de tiempo:** el buscador y los filtros por periodo, medio de pago y
  estado encuentran una venta en segundos sin recorrer listas largas.
- **Mejor servicio al cliente:** la reimpresión entrega una copia exacta del
  ticket original (folio, fecha, medio, productos y total) sin crear una venta
  nueva ni tocar el inventario.
- **Trazabilidad y confianza:** las devoluciones y cancelaciones se guardan como
  movimientos negativos ligados a la venta original, con motivo y fecha. El stock
  regresa al inventario, el reembolso se refleja en el corte abierto y los cortes
  cerrados quedan inmutables como histórico.

### 3. Diseño, flujo, entradas, salidas y comportamiento

La mejora se integra en la pantalla existente **MENÚ DE VENTAS** sin cambiar la
navegación que el usuario ya conoce. Cada tarjeta de venta conserva su detalle
expandible y agrega las acciones **REIMPRIMIR**, **DEVOLVER** (si quedan piezas)
y **CANCELAR** (si no está cancelada).

#### Flujo de búsqueda y filtrado

| Entrada | Salida | Comportamiento esperado |
|---|---|---|
| Texto en el buscador (folio, producto, usuario o medio) + retardo de 450 ms | Lista filtrada de ventas | La API consulta folio, producto, usuario y medio de pago con `LIKE` |
| Botón de periodo (HOY, 7 DÍAS, ESTE MES, TODO o PERSONALIZADO) | Rango de fechas aplicado | Ventas dentro del rango seleccionado |
| Filtro de medio de pago (EFECTIVO, TARJETA, CARTERA DIGITAL, TRANSFERENCIA) | Ventas de ese medio | Solo ventas con el método de pago elegido |
| Filtro de estado (TODAS, COMPLETADA, CON DEVOLUCIÓN, CANCELADA) | Ventas con ese estado | Se resuelve con subconsultas sobre los movimientos de origen |
| Resumen del filtro | Cantidad, total vendido, devuelto y neto cobrado | Se actualiza automáticamente al cambiar filtros |

#### Flujo de devolución parcial

| Entrada | Salida | Comportamiento esperado |
|---|---|---|
| Venta seleccionada + productos con piezas disponibles + cantidad por producto + motivo (≥ 3 caracteres) | Movimiento `DEVOLUCION` insertado | Total negativo, detalle con cantidades negativas, stock sumado y reembolso en el corte abierto |
| Cantidad solicitada mayor a lo disponible | HTTP 409 | Se rechaza con el mensaje «Solo se pueden devolver X pieza(s) de Y» |
| Venta ya cancelada | HTTP 409 | Se rechaza: «La venta está cancelada y ya no admite devoluciones» |

#### Flujo de cancelación

| Entrada | Salida | Comportamiento esperado |
|---|---|---|
| Venta seleccionada + motivo (≥ 3 caracteres) | Movimiento `CANCELACION` insertado | Solo se reembolsa el saldo pendiente (menos lo ya devuelto); stock de piezas restantes sumado |
| Venta ya cancelada | HTTP 409 | Se rechaza: «La venta ya está cancelada» |
| Venta ya devuelta por completo | HTTP 409 | Se rechaza: «La venta ya fue devuelta por completo» |

#### Reglas de negocio implementadas

- Una devolución nunca puede superar las piezas vendidas menos las ya devueltas.
- Una venta cancelada no admite devoluciones ni otra cancelación.
- Una cancelación solo reembolsa el saldo pendiente; no duplica devoluciones previas.
- El reembolso se aplica al corte **abierto**; los cortes cerrados quedan inmutables.
- El stock regresa al inventario en la misma transacción que el movimiento negativo.

#### Modelo de datos

Se agregaron dos columnas a `Venta` (en SQLite y D1, con migración automática para
bases existentes):

| Campo | Tipo | Uso |
|---|---|---|
| `ID_Venta_Origen` | Entero | Folio de la venta que se devuelve o cancela; nulo en ventas normales |
| `Motivo` | Texto | Razón escrita por el usuario; se muestra en la tarjeta y en el detalle del corte |

`Concepto` puede ser `VENTA`, `DEVOLUCION` o `CANCELACION`; el `Total` es negativo
en devoluciones y cancelaciones para que la caja y los reportes lo resten de forma
natural.

### 4. Verificación ejecutada

- `flutter analyze` → **No issues found**
- `flutter test` → **11 pruebas aprobadas**
- Prueba de humo del Worker + D1 (`node pruebas.mjs`) → **TODO CORRECTO**: cubre
  venta, filtros, devolución parcial, cancelación, doble cancelación, devolución
  sobre cancelada, fecha inválida y permisos de la demo.
- Migración probada sobre una base con la tabla `Venta` anterior: se agregaron
  `ID_Venta_Origen` y `Motivo`, y el índice `idx_venta_origen`.

## 7. Publicación

- **GitHub Releases:** ya está publicado
  <https://github.com/AbrahamThekernel/Punto-de-Venta/releases/tag/v1.2.0> con
  el APK firmado, su SHA-256 y los PDF de evidencias. Para futuras versiones,
  adjunta el APK y las notas de `CHANGELOG.md`; el APK no se versiona en git.
  Compílalo con `--dart-define=API_URL=https://TU_DOMINIO/api` para que quien lo
  instale no tenga que configurar nada.
- **Web:** publicada en <https://punto-venta-web.punto-venta-api.workers.dev/>
  como sitio estático de Cloudflare Workers. Para republicarla:
  `flutter build web --release --base-href / --dart-define=API_URL=…` y luego
  `npx wrangler deploy --config wrangler.web.jsonc` desde `cloudflare/`.
- **GitHub Pages (alternativa):** `.github/workflows/deploy-pages.yml` compila la
  web en cada push a `master`, pero requiere que el propietario active
  *Settings → Pages → Source: GitHub Actions* y defina la variable `API_URL`.
- **F-Droid:** el proyecto está preparado para compilar sin keystore propio y sin
  contenido no libre. La receta de ejemplo y los metadatos están en
  `docs/fdroid/` y `fastlane/metadata/android/`; añade también `API_URL` en la
  receta para que la versión de F-Droid funcione al instalarse.

Instrucciones detalladas en [PUBLISHING.md](PUBLISHING.md),
[cloudflare/README.md](cloudflare/README.md) y
[deploy/oracle/README.md](deploy/oracle/README.md).

## Capturas

| Carga | Inicio de sesión |
| --- | --- |
| ![Carga](screenshots/image.png) | ![Inicio de sesión](screenshots/image-1.png) |

| Menú principal | Inventario |
| --- | --- |
| ![Menú](screenshots/image-2.png) | ![Inventario](screenshots/image-3.png) |

| Ventas | Pagos |
| --- | --- |
| ![Ventas](screenshots/image-7.png) | ![Pagos](screenshots/image-12.png) |

| Registro de cuenta | Cortes anteriores |
| --- | --- |
| ![Registro](docs/evidencias/capturas/registro.png) | ![Cortes](docs/evidencias/capturas/cortes.png) |

| Detalle del corte y PDF | Pagos |
| --- | --- |
| ![Detalle del corte](docs/evidencias/capturas/corte_detalle.png) | ![Pagos](screenshots/image-12.png) |

Más capturas en `screenshots/`.

## Créditos y licencias

- Código: GPL-3.0-or-later.
- Fuente Roboto: Apache License 2.0 (`assets/fonts/LICENSE-Roboto.txt`).
- Iconos de Material: Apache License 2.0, incluidos con Flutter.
- Librerías: `http` (BSD-3), `pdf` y `printing` (Apache-2.0),
  `shared_preferences` (BSD-3), `cupertino_icons` (MIT).
