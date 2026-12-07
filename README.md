<<<<<<< HEAD
# INICIO DEL PROYECTO DE PUNTO DE VENTA

## API REST + base de datos SQLite

La aplicación ya no guarda la información en memoria/localStorage. Ahora todos
los productos, ventas, surtidos, bajas y cortes de caja viven en una base de
datos SQLite administrada por una API REST incluida en la carpeta `server/`.
El esquema sigue el modelado del documento
`Modelado_BD_Sistema_Gestion_Inventario.docx`:

| Tabla | Uso en la app |
| --- | --- |
| `Usuario` | Inicio de sesión y roles |
| `Metodo_Pago` | Efectivo, tarjeta, cartera digital y transferencia |
| `Proveedor` | Marcas/proveedores del inventario |
| `Producto` | Inventario, precios, existencias y stock mínimo |
| `Venta` + `Detalle_Venta` | Ventas y productos vendidos |
| `Surtido` + `Detalle_Surtido` | Compras a proveedores |
| `Baja_Producto` | Bajas parciales, totales y temporales |
| `Corte_Caja` | Apertura, cierre y totales del turno |

### 1. Levantar la API

Requiere Node.js 24 o superior (usa el módulo integrado `node:sqlite`, por lo
que no hay que instalar dependencias).

```bash
cd server
npm start
```

La API queda disponible en `http://localhost:3000/api` y crea automáticamente
`server/punto_venta.db` con los usuarios, métodos de pago, proveedores y
productos de ejemplo.

Usuarios de prueba:

| Usuario | Contraseña | Rol |
| --- | --- | --- |
| `admin` | `admin` | Administrador |
| `super` | `super` | Superusuario |
| `user` | `user` | Usuario |

Usuarios **simulados** (datos de ejemplo, sin información personal real; sembrados
en `server/src/db.js`, idempotentes):

| Usuario | Contraseña | Rol |
| --- | --- | --- |
| `simulado.caja` | `simulado123` | Usuario |
| `simulado.admin` | `simulado123` | Administrador |
| `simulado.super` | `simulado123` | Superusuario |

Para reiniciar la base de datos basta con detener la API, borrar
`server/punto_venta.db` y volver a iniciarla.

### 2. Ejecutar la app Flutter

```bash
flutter pub get
flutter run
```

La URL de la API se elige automáticamente:

- Escritorio, web o iOS: `http://localhost:3000/api`.
- Emulador de Android: `http://10.0.2.2:3000/api`.
- Dispositivo físico: hay que indicar la IP de la computadora donde corre la
  API:

```bash
flutter run --dart-define=API_URL=http://192.168.1.10:3000/api
```

La app incluye permisos de Internet y tráfico HTTP para desarrollo local
(Android, iOS y macOS).

### 3. Endpoints principales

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
=======
>>>>>>> bbba44f805b6842a4ada389cf20166f5fd723732

# PANTALLA DE CARGA
![alt text](screenshots/image.png)

# PANTALLA DE INICIO DE SESION
![alt text](screenshots/image-1.png)

# PANTALLA PRINCIPAL (superusuario)
![alt text](screenshots/image-2.png)

# PANTALLA DE INVENTARIO
![alt text](screenshots/image-3.png)
![alt text](screenshots/image-4.png)
![alt text](screenshots/image-5.png)
![ ](screenshots/image-6.png)

# PANTALLA DE VENTAS
![alt text](screenshots/image-7.png)

# PANTALLA DE PROVEEDORES
![alt text](screenshots/image-8.png)
![alt text](screenshots/image-9.png)

# PANTALLA DE REPORTES
![alt text](screenshots/image-10.png)
![alt text](screenshots/image-11.png)

# PANTALLA DE PAGOS
![alt text](screenshots/image-12.png)
![alt text](screenshots/image-13.png)
![alt text](screenshots/image-14.png)
![alt text](screenshots/image-15.png)
![alt text](screenshots/image-16.png)


# PUBLICAR (APK + GitHub Pages)

Ver [PUBLISHING.md](PUBLISHING.md): APK firmado dist/punto_de_venta-1.0.1.apk, web para GitHub Pages en dist/web/, workflow .github/workflows/deploy-pages.yml, verificación de la base de datos desde otro dispositivo y usuarios simulados.
