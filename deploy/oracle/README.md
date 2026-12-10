# API pública de demostración en Oracle Cloud

> **Nota:** la demo pública que usa el APK ya está publicada en **Cloudflare
> Workers + D1** (`https://punto-venta.punto-venta-api.workers.dev/api`, ver
> [`cloudflare/README.md`](../../cloudflare/README.md)). Esta guía de Oracle
> queda como alternativa para quien prefiera su propia VM; no es necesaria para
> usar la app.

Esta guía deja la API encendida 24/7, con HTTPS y una base SQLite persistente,
sin depender de tu computadora. Usa el *Always Free* de Oracle Cloud.

```
Internet ──HTTPS──▶ Caddy (80/443) ──▶ API Node (3000) ──▶ volumen /data/punto_venta.db
```

- `Caddy` obtiene y renueva el certificado HTTPS solo.
- `api` corre el servidor de `server/` dentro de Docker.
- El volumen `punto_de_venta_datos` conserva la base entre reinicios.
- El modo demostración siembra las cuentas `demo` y `demo.caja`, sin las
  cuentas `admin/admin`, `super/super` ni `user/user`.

## 1. Crear la VM

En la consola de Oracle Cloud: **Compute → Instances → Create instance**.

- **Imagen:** Canonical Ubuntu 24.04.
- **Shape:** `VM.Standard.A1.Flex` (Ampere, Always Free) con 4 OCPU y 24 GB,
  o `VM.Standard.E2.1.Micro` si no hay capacidad A1.
- **Red:** asigna una **IPv4 pública**.
- **SSH:** agrega tu llave pública (`~/.ssh/id_ed25519.pub` o la que descargues).
- **Disco:** 50 GB es suficiente.

Si aparece *Out of host capacity* con A1, prueba otro dominio de disponibilidad
o usa la shape Micro.

## 2. Abrir los puertos en Oracle

En **Networking → Virtual Cloud Networks → tu VCN → Security Lists → Default
Security List**, agrega dos reglas de entrada:

| Origen | Protocolo | Puerto |
| --- | --- | --- |
| `0.0.0.0/0` | TCP | `80` |
| `0.0.0.0/0` | TCP | `443` |

El puerto `22` ya debe estar abierto para SSH.

## 3. Entrar e instalar Docker

```bash
ssh -i ruta/a/tu-llave.key ubuntu@IP_PUBLICA
git clone https://github.com/AbrahamThekernel/Punto-de-Venta.git
cd Punto-de-Venta
bash deploy/oracle/install.sh
```

El script instala Docker, habilita el servicio y abre `80`/`443` también en el
firewall de la VM (Oracle trae `iptables` cerrado por defecto).

Cierra la sesión SSH y vuelve a entrar para que tu usuario pertenezca al grupo
`docker`:

```bash
exit
ssh -i ruta/a/tu-llave.key ubuntu@IP_PUBLICA
```

## 4. Configurar el dominio y la contraseña

El APK publicado ya apunta a la demo de Cloudflare, así que si levantas esta VM
usarás otra URL: elige tu subdominio y recompila el APK (o cambia el servidor
desde la pantalla de inicio de sesión).

1. Entra a [duckdns.org](https://www.duckdns.org) (puedes iniciar sesión con
   GitHub o Google), crea el subdominio `punto-venta-utng` y apunta `current ip`
   a la IP pública de la VM. Anota tu *token*.
2. Copia y edita el archivo de entorno:

```bash
cd ~/Punto-de-Venta/deploy/oracle
cp .env.example .env
nano .env
```

```dotenv
DOMAIN=punto-venta-utng.duckdns.org
DEMO_PASSWORD=una-clave-para-la-demo
```

`DOMAIN` va **sin** `https://` y **sin** ruta.

Si prefieres otro nombre, cambia `DOMAIN` y compila el APK con
`--dart-define=API_URL=https://TU_DOMINIO/api`.

Para comprobar el DNS antes de levantar Caddy:

```bash
getent hosts punto-venta-utng.duckdns.org
# debe mostrar la IP pública de la VM
```

## 5. Levantar la API

```bash
docker compose up -d --build
docker compose ps
docker compose logs -f caddy
```

La primera vez Caddy tarda unos segundos en emitir el certificado. Cuando
termine, prueba desde tu computadora:

```bash
curl https://TU_DOMINIO/api/health
```

Debe responder algo como:

```json
{"ok":true,"servicio":"punto-de-venta-api","demo":true,"fecha":"..."}
```

La API queda en `https://TU_DOMINIO/api`.

## 6. Usar la app

El APK de **GitHub Releases** ya viene compilado con la demo de Cloudflare
(`https://punto-venta.punto-venta-api.workers.dev/api`), así que no necesita esta
VM. Instálalo y entra con:

| Usuario | Contraseña | Rol |
| --- | --- | --- |
| `demo` | la de `DEMO_PASSWORD` | Administrador |
| `demo.caja` | la de `DEMO_PASSWORD` | Usuario |

Si usaste otro dominio, o quieres recompilar, toca **«SERVIDOR: …»** en el login
o compila con:

```bash
flutter build apk --release --dart-define=API_URL=https://TU_DOMINIO/api
```

La web publicada está en Cloudflare
(<https://punto-venta-web.punto-venta-api.workers.dev/>). Si usas GitHub Pages
como alternativa, define la variable de repositorio `API_URL` con
`https://TU_DOMINIO/api` (Settings → Secrets and variables → Actions → Variables).
GitHub Pages sirve por HTTPS, así que la API también debe ser HTTPS.

## 7. Actualizar y reiniciar la demo

Actualizar el código:

```bash
cd ~/Punto-de-Venta
git pull
cd deploy/oracle
docker compose up -d --build
```

Borrar los datos y volver a sembrar la demo:

```bash
cd ~/Punto-de-Venta/deploy/oracle
./reiniciar-demo.sh
```

Respaldo de la base:

```bash
cd ~/Punto-de-Venta/deploy/oracle
docker run --rm \
  -v punto_de_venta_datos:/data \
  -v "$PWD":/backup \
  alpine tar czf "/backup/punto_venta-$(date +%F).tar.gz" -C /data .
```

## 8. Seguridad y límites

Esta configuración es para una **demo pública**, no para datos reales:

- Cualquiera que conozca `DEMO_PASSWORD` puede modificar inventario, ventas y
  caja. No cargues información de clientes.
- La API no usa tokens de sesión: el cliente envía el identificador de usuario.
  Para producción habría que añadir autenticación por token y permisos por
  endpoint.
- En modo demo la administración de usuarios está bloqueada y el login tiene un
  límite de 20 intentos por minuto y por IP.
- No publiques el puerto `3000`; solo Caddy debe estar expuesto.
- Cambia `DEMO_PASSWORD` antes de compartir la URL.
- El *Always Free* de Oracle no cobra la VM Ampere/Micro dentro de sus límites,
  pero revisa tu cuenta y la región.

## 9. Si algo falla

| Síntoma | Qué revisar |
| --- | --- |
| `curl http://IP/api/health` funciona pero HTTPS no | Faltan los puertos 80/443 en la *Security List* o en `iptables`. |
| Caddy no obtiene el certificado | `docker compose logs caddy`; el DNS de `TU_DOMINIO` debe apuntar a la IP y el puerto 80 debe ser accesible desde Internet. |
| `docker compose` pide sudo | Cierra y vuelve a entrar por SSH después de `install.sh`. |
| La app no conecta | La URL debe terminar en `/api` y empezar con `https://`; prueba `/api/health` en el navegador. |
| La base se reinició | `docker compose down` sin borrar el volumen no pierde datos; `reiniciar-demo.sh` sí los borra a propósito. |

Para ver las reglas del firewall:

```bash
sudo iptables -L INPUT -n --line-numbers
```
