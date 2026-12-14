# Publicación — Punto de Venta 1.2.0+6

Guía para distribuir la app por **GitHub Releases**, **web en Cloudflare** y
**F-Droid**, siguiendo el *Manual para publicar y distribuir gratis aplicaciones
Flutter*. La app es GPL-3.0-or-later y no contiene servicios propietarios.

- Paquete: `mx.utng.puntodeventa`
- Versión: `1.2.0+6`
- APK: `build/app/outputs/flutter-apk/app-release.apk` (no se versiona en git)
- Servidor: `cloudflare/` (Workers + D1) y `server/` (Node.js 24 + `node:sqlite`)

## 1. Dónde vive la API

La app no guarda datos localmente: siempre habla con una API REST. La demo pública
está en **Cloudflare Workers + D1** (gratis, sin tarjeta y siempre encendida):

- API: <https://punto-venta.punto-venta-api.workers.dev/api>
- Guía y script: [`cloudflare/README.md`](cloudflare/README.md)

```powershell
cd cloudflare
powershell -ExecutionPolicy Bypass -File .\desplegar.ps1
```

La alternativa con una VM propia (Docker + Caddy + volumen persistente) sigue en
[`deploy/oracle/README.md`](deploy/oracle/README.md).

En la app, la dirección se cambia desde **Inicio de sesión → «SERVIDOR: …»**,
donde también puedes probarla, y se guarda en el dispositivo. Al compilar se fija
con `--dart-define=API_URL=https://TU_DOMINIO/api`, de modo que quien instale el
APK no tenga que escribir nada.

GitHub Pages es estático y **no** incluye base de datos: la web necesita la misma
API con HTTPS.

### Modo demostración

Con `DEMO_MODE=true` el servidor crea solo las cuentas `demo` y `demo.caja`
(contraseña `DEMO_PASSWORD`), permite el autorregistro de cuentas con rol
`USUARIO`, bloquea la administración de usuarios y limita el login a 20 intentos
por minuto y por IP y el registro a 10 cuentas por minuto y por IP. Es lo
recomendado para una URL pública: cualquiera puede probar la app, pero no
acceder a cuentas de administración con contraseñas conocidas.

La demo también siembra dos cortes cerrados de ejemplo la primera vez que se
inicia con una base vacía, para que **CORTES ANTERIORES** y el PDF se puedan
probar sin registrar ventas antes.

> Una demo pública es de solo prueba: cualquiera con la contraseña puede cambiar
> inventario y ventas. No cargues datos reales de clientes.

## 2. Firma

`android/app/build.gradle.kts` lee `android/key.properties` (ignorado por git).
Si el archivo existe, firma con la clave de distribución; si no existe, usa la
firma de depuración y **el build continúa**. Eso permite compilar en CI y en
F-Droid sin tu clave privada.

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

**Respalda el keystore y las contraseñas.** Sin ellos no podrás actualizar el
APK. Nunca los subas a git, a un Release ni a la nube compartida.

## 3. Compilar

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --dart-define=API_URL=https://TU_DOMINIO/api
```

Verifica el resultado:

```bash
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
```

Guarda una copia con nombre de versión (por ejemplo
`dist/punto_de_venta-1.2.0.apk`) solo para adjuntarla al Release; `dist/` está
ignorado por git.

## 4. GitHub Releases

1. Actualiza `version` en `pubspec.yaml` y `CHANGELOG.md`.
2. Confirma los cambios y crea el tag:

   ```bash
   git add -A
   git commit -m "Punto de Venta 1.2.0"
   git tag -a v1.2.0 -m "Punto de Venta 1.2.0"
   git push origin master --tags
   ```

3. En GitHub: *Releases → Draft a new release*, elige `v1.2.0`, adjunta el APK
   firmado y pega las notas de `CHANGELOG.md`.
4. No adjuntes keystore, `key.properties`, `punto_venta.db` ni datos de usuarios.

El APK de GitHub Releases y el de F-Droid **no son intercambiables**: cada
tienda firma con una clave distinta. Si publicas en ambas, documenta que hay que
desinstalar una para instalar la otra.

## 5. Web publicada

La web está en <https://punto-venta-web.punto-venta-api.workers.dev/>, publicada
como sitio estático de Cloudflare Workers. Para actualizarla:

```bash
flutter build web --release --base-href / \
  --dart-define=API_URL=https://punto-venta.punto-venta-api.workers.dev/api
cd cloudflare
npx wrangler deploy --config wrangler.web.jsonc
```

GitHub Pages queda como alternativa: `.github/workflows/deploy-pages.yml` compila
la web en cada push a `master` y la publica con `base-href`
`/<nombre-del-repo>/`. En *Settings → Pages → Build and deployment → Source*
elige **GitHub Actions** (si no, el paso *Setup Pages* falla con «Get Pages site
failed»). Solo el propietario del repositorio puede activarlo. Después configura
en *Settings → Secrets and variables → Actions* la variable `API_URL` con la URL
HTTPS de la API (`https://punto-venta.punto-venta-api.workers.dev/api`).

## 6. F-Droid

Requisitos que ya cumple el proyecto:

- Licencia libre explícita (`LICENSE`, GPL-3.0-or-later).
- Sin recursos ni dependencias propietarias (fuente Roboto, Apache 2.0).
- Sin anuncios, trackers ni Google Play Services.
- Build `release` sin keystore privado.
- Código y servidor en el mismo repositorio público.

La plantilla de receta está en `docs/fdroid/mx.utng.puntodeventa.yml`. Para
enviarla:

1. Crea una cuenta en GitLab y haz fork de
   [`fdroid/fdroiddata`](https://gitlab.com/fdroid/fdroiddata).
2. Copia la receta a `metadata/mx.utng.puntodeventa.yml`, ajusta `commit` al tag
   publicado, la versión de Flutter y añade
   `--dart-define=API_URL=https://TU_DOMINIO/api` al comando de build para que la
   app recién instalada ya tenga servidor.
3. Abre un *merge request* explicando cómo probar la app con la demo pública.
4. Atiende la revisión: suelen pedir builds reproducibles y confirmar que el
   APK corresponde al código del tag.

F-Droid firma la app con **su** clave. Una vez incluida, las actualizaciones
deben llegar por F-Droid o por un repositorio propio firmado con la misma clave;
no se puede actualizar encima con el APK de GitHub.

## 7. Antes de publicar de verdad

- Despliega la API con `DEMO_MODE=true` y cambia `DEMO_PASSWORD` antes de
  compartir la URL.
- Si vas a usarla con datos reales, desactiva `DEMO_MODE`, crea cuentas propias y
  elimina `admin/admin`, `super/super`, `user/user` y los usuarios `simulado.*`.
- Sirve la API solo por **HTTPS** (Caddy lo hace automático) y no publiques el
  puerto `3000`.
- Define la política de privacidad y el aviso de tratamiento de datos.
- Configura respaldos automáticos de SQLite y prueba la restauración
  (`deploy/oracle/README.md`, sección 7).
- Revisa que no haya datos reales de clientes en capturas ni en la base.
- Comprueba el historial de git antes de publicar:
  `git log --all -- android/key.properties`.

## 8. Usuarios de prueba

Servidor local (`DEMO_MODE` desactivado):

| Usuario | Contraseña | Rol |
| --- | --- | --- |
| `admin` | `admin` | Administrador |
| `super` | `super` | Superusuario |
| `user` | `user` | Usuario |
| `simulado.caja` | `simulado123` | Usuario (datos de ejemplo) |
| `simulado.admin` | `simulado123` | Administrador (datos de ejemplo) |
| `simulado.super` | `simulado123` | Superusuario (datos de ejemplo) |

Servidor con `DEMO_MODE=true` (el de la demo pública):

| Usuario | Contraseña | Rol |
| --- | --- | --- |
| `demo` | `DEMO_PASSWORD` (por omisión `demo123`) | Administrador |
| `demo.caja` | `DEMO_PASSWORD` | Usuario |

Las cuentas `simulado.*` existen solo para demostraciones; no son personas
reales.

## 9. Pruebas

```bash
flutter analyze
flutter test
cd server && npm start
```

Las pruebas de modelo verifican el historial de cortes y sus ventas. En
`cloudflare/`, `node pruebas.mjs --registro` prueba además el autorregistro y
deja una cuenta `USUARIO` en la base (bórrala con `wrangler d1 execute` si hace
falta).
