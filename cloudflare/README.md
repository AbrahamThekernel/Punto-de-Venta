# API del punto de venta en Cloudflare Workers + D1

Backend público y siempre disponible para la app **Punto de Venta UTNG**.
Es el mismo contrato que `server/src/index.js` (Node), pero con:

- Consultas asíncronas a **D1** (SQLite administrado por Cloudflare).
- Contraseñas con **PBKDF2-SHA256** vía Web Crypto.
- Esquema y datos de ejemplo creados solos en la primera petición; la demo
  incluye dos cortes cerrados con ventas para el historial.
- Modo demo (`DEMO_MODE=true`) con las cuentas `demo` y `demo.caja` y
  autorregistro de cuentas `USUARIO`.
- Devoluciones y cancelaciones como movimientos negativos ligados a la venta
  original. El stock regresa al inventario y el reembolso se registra en el
  corte abierto; las bases existentes migran solas al primer arranque.

El plan gratuito de Cloudflare no pide tarjeta y alcanza de sobra para una demo
(100 000 peticiones al día en Workers y 5 millones de filas leídas al día en D1).

## Demo publicada

- API: <https://punto-venta.punto-venta-api.workers.dev/api>
- Salud: <https://punto-venta.punto-venta-api.workers.dev/api/health>
- Cuentas: `demo` / `demo123` (administrador) y `demo.caja` / `demo123` (cajero).
  También puedes crear una cuenta nueva con **CREAR CUENTA NUEVA**; nace con rol
  `USUARIO` y acceso a pagos, corte de caja e historial de cortes.

---

## Ruta rápida (un solo comando)

En Windows:

```powershell
cd cloudflare
powershell -ExecutionPolicy Bypass -File .\desplegar.ps1
```

En Linux/macOS:

```bash
cd cloudflare
chmod +x desplegar.sh
./desplegar.sh
```

El script inicia sesión, crea la base D1, escribe su `database_id`, publica el
Worker, corre las pruebas y al final imprime la URL de la API y el comando para
compilar el APK. Los pasos manuales de abajo sirven si prefieres hacerlo a mano.

---

## 1. Requisitos

- Node.js 20 o superior.
- Una cuenta gratuita en <https://dash.cloudflare.com/sign-up>.

## 2. Instalar dependencias

```bash
cd cloudflare
npm install
```

## 3. Iniciar sesión en Cloudflare

```bash
npx wrangler login
```

Se abre el navegador; autoriza a Wrangler con tu cuenta.

## 4. Crear la base de datos D1

```bash
npx wrangler d1 create punto-venta-db
```

El comando imprime un bloque con `database_id`. Copia ese valor en
`wrangler.jsonc`, en el campo `database_id` (sustituye los ceros de ejemplo):

```jsonc
"d1_databases": [
  {
    "binding": "DB",
    "database_name": "punto-venta-db",
    "database_id": "a1b2c3d4-...."
  }
]
```

El esquema **no** hay que aplicarlo a mano: el Worker ejecuta
`CREATE TABLE IF NOT EXISTS` y siembra métodos de pago, proveedores y productos
en la primera petición. Si prefieres crearlo antes:

```bash
npx wrangler d1 execute punto-venta-db --remote --file=schema.sql
```

## 5. Definir la contraseña de la demo (recomendado)

```bash
npx wrangler secret put DEMO_PASSWORD
```

Escribe la contraseña cuando la pida (por ejemplo `demo123`). Es la que usarán
`demo` y `demo.caja`. Si no la defines, vale `demo123`.

## 6. Publicar

```bash
npx wrangler deploy
```

Wrangler muestra la URL, parecida a:

```
https://punto-venta-api.TU-SUBDOMINIO.workers.dev
```

La API queda en `https://punto-venta-api.TU-SUBDOMINIO.workers.dev/api`.

Comprueba la salud:

```bash
curl https://punto-venta-api.TU-SUBDOMINIO.workers.dev/api/health
```

Debe responder:

```json
{ "ok": true, "servicio": "punto-de-venta-api", "demo": true, ... }
```

## 7. Probar el flujo completo

Con el servidor local (`npx wrangler dev`) o contra la URL publicada:

```bash
node pruebas.mjs
node pruebas.mjs https://punto-venta-api.TU-SUBDOMINIO.workers.dev
```

La prueba revisa salud, CORS, login demo, catálogo, surtido, venta, caja,
historial de cortes, reporte, filtros de ventas, devolución parcial,
cancelación y sus validaciones de error. Añade `--registro` para probar también
el autorregistro (deja una cuenta creada).

## 8. Apuntar la app a la API publicada

```bash
flutter build apk --release \
  --dart-define=API_URL=https://punto-venta-api.TU-SUBDOMINIO.workers.dev/api
```

También se puede cambiar desde la app con **Cambiar servidor** en la pantalla
de inicio de sesión.

---

## Cuentas de la demo

| Usuario     | Contraseña            | Rol           |
|-------------|-----------------------|---------------|
| `demo`      | `DEMO_PASSWORD`       | ADMINISTRADOR |
| `demo.caja` | `DEMO_PASSWORD`       | USUARIO       |

En modo demo:

- No existen `admin`, `super`, `user` ni `simulado.*`; si la base venía de un
  volumen anterior, sus contraseñas se invalidan.
- `GET/POST /api/usuarios` responde **403**: nadie puede administrar usuarios.
- El login está limitado a **20 intentos por minuto por IP** (responde 429).
- El autorregistro está limitado a **10 cuentas por minuto por IP** y a **300
  cuentas** en total (responde 429 al llegar al límite).
- Si la base está vacía, se crean dos cortes cerrados de ejemplo con ventas para
  que **CORTES ANTERIORES** y el PDF se puedan probar desde el primer uso.

## Operación

| Tarea | Comando |
|---|---|
| Ver registros en vivo | `npx wrangler tail` |
| Reiniciar los datos de la demo | `npx wrangler d1 execute punto-venta-db --remote --command "DELETE FROM Detalle_Venta; DELETE FROM Venta; DELETE FROM Detalle_Surtido; DELETE FROM Surtido; DELETE FROM Baja_Producto; DELETE FROM Corte_Caja; DELETE FROM Producto; DELETE FROM Proveedor; DELETE FROM Metodo_Pago; DELETE FROM Usuario; DELETE FROM Login_Intento;"` |
| Revisar tablas | `npx wrangler d1 execute punto-venta-db --remote --command "SELECT name FROM sqlite_master WHERE type='table'"` |
| Ver productos | `npx wrangler d1 execute punto-venta-db --remote --command "SELECT ID_Producto, Nombre, Existencia FROM Producto"` |
| Borrar la base | `npx wrangler d1 delete punto-venta-db` |

Después de reiniciar los datos, la siguiente petición vuelve a sembrar cuentas,
métodos de pago, proveedores, productos de ejemplo y los dos cortes cerrados de
la demo.

## Notas

- La zona horaria del negocio está fija en **America/Mexico_City** (UTC−6) en
  `src/index.js` (`OFFSET_HORAS`). Ajústala si el punto de venta cambia de zona.
- `DEMO_MODE=true` está en `wrangler.jsonc`. Si algún día quieres cuentas reales,
  cámbialo a `false` **antes** de crear datos; el Worker sembrará `admin/admin`,
  `super/super` y `user/user` (cámbialas al primer uso).
- No subas `node_modules/`, `.wrangler/` ni `.dev.vars` al repositorio.
- El despliegue en Oracle Cloud (`deploy/oracle/`) queda como alternativa; este
  Worker lo sustituye para la demo pública.
