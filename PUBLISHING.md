# Publicación — Punto de Venta 1.0.2+3

Guía para distribuir la app por **GitHub Releases**, **GitHub Pages** y
**F-Droid**, siguiendo el *Manual para publicar y distribuir gratis aplicaciones
Flutter*. La app es GPL-3.0-or-later y no contiene servicios propietarios.

- Paquete: `mx.utng.puntodeventa`
- Versión: `1.0.2+3`
- APK: `build/app/outputs/flutter-apk/app-release.apk` (no se versiona en git)
- Servidor: `server/` (Node.js 24 + `node:sqlite`)

## 1. La app necesita el servidor

La API escucha en `0.0.0.0` y permite CORS, así que un dispositivo en la misma
red puede usarla apuntando a `http://<IP_DEL_SERVIDOR>:3000/api`. GitHub Pages
es estático y **no** incluye base de datos: la web necesita una API con HTTPS.

En la app, la dirección se cambia desde **Inicio de sesión → «SERVIDOR: …»** y
se guarda en el dispositivo. También se puede fijar al compilar con
`--dart-define=API_URL=...`.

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
flutter build apk --release
```

Verifica el resultado:

```bash
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
```

Guarda una copia con nombre de versión (por ejemplo
`dist/punto_de_venta-1.0.2.apk`) solo para adjuntarla al Release; `dist/` está
ignorado por git.

## 4. GitHub Releases

1. Actualiza `version` en `pubspec.yaml` y `CHANGELOG.md`.
2. Confirma los cambios y crea el tag:

   ```bash
   git add -A
   git commit -m "Punto de Venta 1.0.2"
   git tag -a v1.0.2 -m "Punto de Venta 1.0.2"
   git push origin master --tags
   ```

3. En GitHub: *Releases → Draft a new release*, elige `v1.0.2`, adjunta el APK
   firmado y pega las notas de `CHANGELOG.md`.
4. No adjuntes keystore, `key.properties`, `punto_venta.db` ni datos de usuarios.

El APK de GitHub Releases y el de F-Droid **no son intercambiables**: cada
tienda firma con una clave distinta. Si publicas en ambas, documenta que hay que
desinstalar una para instalar la otra.

## 5. GitHub Pages

`.github/workflows/deploy-pages.yml` compila la web en cada push a `master` y la
publica con `base-href` `/<nombre-del-repo>/`. Configura en *Settings → Secrets
and variables → Actions* la variable `API_URL` con la URL HTTPS de la API
(por ejemplo `https://api.tu-dominio.com/api`). Sin ella, la web abre pero no
puede iniciar sesión.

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
   publicado y la versión de Flutter.
3. Abre un *merge request* explicando cómo probar la app con el servidor.
4. Atiende la revisión: suelen pedir builds reproducibles y confirmar que el
   APK corresponde al código del tag.

F-Droid firma la app con **su** clave. Una vez incluida, las actualizaciones
deben llegar por F-Droid o por un repositorio propio firmado con la misma clave;
no se puede actualizar encima con el APK de GitHub.

## 7. Antes de publicar de verdad

- Cambia las contraseñas de demostración (`admin`, `super`, `user`,
  `simulado.*`) y elimina las cuentas que no se usen.
- Sirve la API por **HTTPS** con un certificado válido y restringe CORS.
- Define la política de privacidad y el aviso de tratamiento de datos.
- Configura respaldos automáticos de SQLite y prueba la restauración.
- Revisa que no haya datos reales de clientes en capturas ni en la base.
- Comprueba el historial de git antes de publicar:
  `git log --all -- android/key.properties`.

## 8. Usuarios de prueba

| Usuario | Contraseña | Rol |
| --- | --- | --- |
| `admin` | `admin` | Administrador |
| `super` | `super` | Superusuario |
| `user` | `user` | Usuario |
| `simulado.caja` | `simulado123` | Usuario (datos de ejemplo) |
| `simulado.admin` | `simulado123` | Administrador (datos de ejemplo) |
| `simulado.super` | `simulado123` | Superusuario (datos de ejemplo) |

Las cuentas `simulado.*` existen solo para demostraciones; no son personas
reales.

## 9. Pruebas

```bash
flutter analyze
flutter test
cd server && npm start
```
