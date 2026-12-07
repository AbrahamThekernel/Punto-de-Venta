# Publicación gratuita — Punto de Venta (Flutter)

Preparado siguiendo el **Manual para publicar y distribuir gratis aplicaciones
Flutter** (`Manual-para-Publicar-Apps-Flutter-Gratis.docx`), §2–§5 (APK firmado),
§7 (Flutter Web + GitHub Pages) y §12 (lista de verificación).

## 1) Verificación previa: ¿la base de datos puede servir a otro dispositivo?

**Sí (en la misma red / con servidor accesible).** Antes de empaquetar, se verificó
empíricamente el backend `server/` (Node.js + SQLite `node:sqlite`):

- `server.listen(PORT, '0.0.0.0')` → acepta conexiones desde cualquier interfaz,
  no solo `localhost`. (`server/src/index.js`)
- CORS abierto: `Access-Control-Allow-Origin: *`, métodos `GET,POST,PUT,PATCH,DELETE,OPTIONS`
  + preflight `OPTIONS` → una app instalada en **otro dispositivo** (móvil, navegador)
  puede llamar a la API.
- La API fue alcanzada tanto por `127.0.0.1:3000` como por la **IP de red local**
  `http://192.168.100.55:3000/api` desde un cliente sin sesión:
  - `POST /api/auth/login` → `200`
  - `GET /api/productos` → `200` (6 productos semilla)
  - `POST /api/usuarios` (superusuario) → `201` y el usuario creado puede iniciar sesión
  - datos persisten entre peticiones (SQLite en `server/punto_venta.db`, WAL).
- Base de datos configurable con `DB_PATH`; puerto con `PORT` (default `3000`).

Requisito del otro dispositivo: estar en la misma red y apuntar la app a
`http://<IP_DEL_SERVIDOR>:3000/api`. No sirve `localhost` (en un dispositivo,
`localhost` es él mismo).

### IMPORTANTE (manual §7.3)
**GitHub Pages es un sitio estático. NO proporciona base de datos ni servidor.**
La app web publicada en Pages necesita que la API + SQLite se sirvan por separado
(otra máquina/servicio con **HTTPS**). La web servida por `https://...github.io`
no puede llamar a una API `http://` local sin ser bloqueada (contenido mixto) ni
a `localhost`. Configura `API_URL` (ver §4).

## 2) Artefactos preparados

```
dist/
├── punto_de_venta-1.0.1.apk     # APK de publicación (firmado, §3-§4)
└── web/                         # Flutter Web compilada para GitHub Pages
```

- **APK Android:** `flutter build apk --release` (nombre visible "Punto de Venta",
  `version: 1.0.1+2`, `INTERNET` permitido). Verificado `apksigner verify` →
  certificado `CN=Punto de Venta, OU=Desarrollo, O=UTNG, C=MX`.
- **Web para Pages:** `flutter build web --release --base-href /Punto-de-Venta/`.

## 3) Firma (manual §3)

Keystore de subida generado **fuera del repositorio** (no se sube a git):

```
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

`android/key.properties` (gitignored) + `android/app/build.gradle.kts`
(`signingConfigs { create("release") { ... } }`). `.gitignore` excluye
`key.properties`, `*.jks`, `*.keystore`. **Nunca** subas keystore ni contraseñas.

## 4) Reconstruir (API_URL)

```bash
# APK (servidor en la misma red; usa la IP del equipo que corre server/)
flutter build apk --release --dart-define=API_URL=http://<IP_DEL_SERVIDOR>:3000/api

# Web para GitHub Pages
flutter build web --release --base-href /Punto-de-Venta/ \
  --dart-define=API_URL=https://<API_HTTPS>/api
```

En GitHub Actions, define la **variable** `API_URL` en el repo (`.github/workflows/deploy-pages.yml`).
En Android, una app instalada en otro dispositivo **no** puede usar `localhost`
ni `10.0.2.2` (eso es solo el emulador); usa la IP del servidor.

## 5) Subir a GitHub

1. **Web (GitHub Pages):** `.github/workflows/deploy-pages.yml` compila y despliega
   `build/web`. En el repo: *Settings → Pages → Source = GitHub Actions*.
   `base-href` = `/<nombre-del-repo>/`. (manual §7.1–§7.3)
   También puedes publicar `dist/web` como carpeta estática.
2. **APK (GitHub Releases, manual §5):** crea un *Release* (`v1.0.1`), adjunta
   `dist/punto_de_venta-1.0.1.apk`, incluye instrucciones y notas de versión.
   **No** adjuntes keystore, contraseñas ni datos de usuarios.
3. **Base de datos:** sirve `server/` (`npm start`, `DB_PATH`, `PORT`) por separado;
   **no** subas `punto_venta.db*` ni secretos.

## 6) Usuarios simulados (datos de ejemplo, sin información personal)

Sembrados en `server/src/db.js` (`INSERT OR IGNORE`, idempotente). Contraseñas
simuladas; **no** son cuentas reales ni datos personales.

| Usuario | Contraseña | Rol | Nombre |
|---|---|---|---|
| `admin` | `admin` | ADMINISTRADOR | Administrador del sistema |
| `super` | `super` | SUPERUSUARIO | Superusuario del sistema |
| `user` | `user` | USUARIO | Usuario de mostrador |
| `simulado.caja` | `simulado123` | USUARIO | Cajera Simulada (datos de ejemplo) |
| `simulado.admin` | `simulado123` | ADMINISTRADOR | Administradora Simulada (datos de ejemplo) |
| `simulado.super` | `simulado123` | SUPERUSUARIO | Superusuario Simulado (datos de ejemplo) |

> Cambia estas contraseñas y no expongas datos reales antes de una publicación
> comercial. Las partes de usuario se llenan con datos simulados.

## 7) Cómo ejecutar la base de datos

```bash
cd server
npm start            # node src/index.js  → http://localhost:3000/api
# variables opcionales: PORT=3000 DB_PATH=./punto_venta.db
```

## 8) Pruebas

```bash
flutter test         # Flutter
flutter analyze
cd server && node --test   # si agregas pruebas al backend
```
