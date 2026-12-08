# Punto de Venta — Inventario y caja

Aplicación Flutter para pequeños comercios: control de inventario, ventas, cobros,
proveedores, reportes y corte de caja. Los datos viven en una base SQLite
administrada por una API REST incluida en `server/`.

- **Versión:** 1.0.2+3
- **Paquete Android:** `mx.utng.puntodeventa`
- **Licencia:** GPL-3.0-or-later (ver [LICENSE](LICENSE))
- **Plataformas:** Android (principal), web y escritorio

> **La app necesita el servidor.** No usa servicios en la nube ni anuncios: se
> conecta a la API Node/SQLite de este repositorio. Sin el servidor encendido no
> se puede iniciar sesión.

## Contenido

- [Requisitos](#requisitos)
- [Levantar la API](#1-levantar-la-api)
- [Ejecutar la app](#2-ejecutar-la-app)
- [Elegir el servidor desde la app](#3-elegir-el-servidor-desde-la-app)
- [Endpoints principales](#4-endpoints-principales)
- [Compilar y firmar](#5-compilar-y-firmar)
- [Pruebas](#6-pruebas)
- [Publicación](#7-publicación)
- [Capturas](#capturas)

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
usuarios, métodos de pago, proveedores y productos de ejemplo. Variables
opcionales: `PORT` (3000) y `DB_PATH`.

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

Usuarios de demostración:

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

Cambia estas contraseñas antes de usar la app con datos reales. Para reiniciar
la base, detén la API, borra `server/punto_venta.db` y vuelve a iniciarla.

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
```

## 3. Elegir el servidor desde la app

En la pantalla de inicio de sesión, toca la línea **«SERVIDOR: …»** para abrir el
diálogo donde puedes escribir la dirección de la API, guardarla o restablecer la
de fábrica. La dirección se conserva en el dispositivo, así que un APK publicado
sirve en cualquier red sin recompilar.

## 4. Endpoints principales

| Método | Ruta | Descripción |
| --- | --- | --- |
| `POST` | `/api/auth/login` | Iniciar sesión |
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
| `GET/POST` | `/api/ventas` | Historial/registrar venta |
| `GET` | `/api/caja/actual` | Estado del turno |
| `PATCH` | `/api/caja/fondo` | Cambiar fondo inicial |
| `POST` | `/api/caja/pagos` | Pago suelto |
| `POST` | `/api/caja/cerrar` | Cerrar corte |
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

Las pruebas de widget cubren el arranque y la pantalla de inicio de sesión.
`docs/evidencias/compilacion.txt` conserva una salida de referencia.

## 7. Publicación

- **GitHub Releases:** adjunta el APK firmado y las notas de `CHANGELOG.md`.
  El APK no se versiona en git; se sube como activo del Release.
- **GitHub Pages:** `.github/workflows/deploy-pages.yml` compila la web en cada
  push a `master`. Configura la variable `API_URL` con la URL HTTPS del servidor.
- **F-Droid:** el proyecto está preparado para compilar sin keystore propio y sin
  contenido no libre. La receta de ejemplo y los metadatos están en
  `docs/fdroid/` y `fastlane/metadata/android/`.

Instrucciones detalladas en [PUBLISHING.md](PUBLISHING.md).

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

Más capturas en `screenshots/`.

## Créditos y licencias

- Código: GPL-3.0-or-later.
- Fuente Roboto: Apache License 2.0 (`assets/fonts/LICENSE-Roboto.txt`).
- Iconos de Material: Apache License 2.0, incluidos con Flutter.
- Librerías: `http` (BSD-3), `pdf` y `printing` (Apache-2.0),
  `shared_preferences` (BSD-3), `cupertino_icons` (MIT).
