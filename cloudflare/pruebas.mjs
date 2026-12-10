// Prueba de humo de la API (Worker + D1).
//
// Uso:
//   node pruebas.mjs                      # contra http://127.0.0.1:8787
//   node pruebas.mjs https://mi-api.workers.dev
//
// Recorre el flujo real que usa la app: salud, login demo, catálogo, venta,
// caja, reporte y bloqueo de la administración de usuarios en modo demo.

const BASE = (process.argv[2] || process.env.API_URL || 'http://127.0.0.1:8787')
  .replace(/\/+$/, '')
  .replace(/\/api$/, '');
const PASSWORD = process.env.DEMO_PASSWORD || 'demo123';

let fallos = 0;

function revisar(condicion, mensaje, detalle) {
  if (condicion) {
    console.log(`  ok   ${mensaje}`);
  } else {
    fallos += 1;
    console.log(`  FALLA ${mensaje}`);
    if (detalle !== undefined) {
      console.log(`        ${JSON.stringify(detalle).slice(0, 500)}`);
    }
  }
}

async function pedir(method, ruta, body) {
  const respuesta = await fetch(`${BASE}${ruta}`, {
    method,
    headers: body === undefined ? {} : { 'Content-Type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  let datos = null;
  const texto = await respuesta.text();
  try {
    datos = texto ? JSON.parse(texto) : null;
  } catch {
    datos = texto;
  }
  return { status: respuesta.status, datos, headers: respuesta.headers };
}

function fechaLocal() {
  return new Date(Date.now() - 6 * 3600 * 1000).toISOString().slice(0, 10);
}

const meses = [
  'ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO',
  'JULIO', 'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE',
];

console.log(`Probando ${BASE}\n`);

// ---------------------------------------------------------------------------
console.log('Salud y CORS');
const salud = await pedir('GET', '/api/health');
revisar(salud.status === 200, 'GET /api/health responde 200', salud);
revisar(salud.datos?.ok === true, 'la API se reporta sana', salud.datos);

const preflight = await fetch(`${BASE}/api/productos`, {
  method: 'OPTIONS',
  headers: { Origin: 'http://localhost', 'Access-Control-Request-Method': 'GET' },
});
revisar(preflight.status === 204, 'OPTIONS responde 204', preflight.status);
revisar(
  preflight.headers.get('access-control-allow-origin') === '*',
  'CORS permite cualquier origen',
  preflight.headers.get('access-control-allow-origin'),
);

// ---------------------------------------------------------------------------
console.log('\nAutenticación');
const loginDemo = await pedir('POST', '/api/auth/login', { usuario: 'demo', contrasena: PASSWORD });
revisar(loginDemo.status === 200, 'demo inicia sesión', loginDemo);
revisar(loginDemo.datos?.rol === 'ADMINISTRADOR', 'demo es ADMINISTRADOR', loginDemo.datos);

const loginCaja = await pedir('POST', '/api/auth/login', { usuario: 'demo.caja', contrasena: PASSWORD });
revisar(loginCaja.status === 200, 'demo.caja inicia sesión', loginCaja);
const cajaId = loginCaja.datos?.id;

const loginMal = await pedir('POST', '/api/auth/login', { usuario: 'demo', contrasena: 'incorrecta' });
revisar(loginMal.status === 401, 'contraseña incorrecta responde 401', loginMal);

const loginAdmin = await pedir('POST', '/api/auth/login', { usuario: 'admin', contrasena: 'admin' });
revisar(loginAdmin.status === 401, 'la cuenta admin no existe en la demo', loginAdmin);

// ---------------------------------------------------------------------------
console.log('\nCatálogo e inventario');
const productos = await pedir('GET', '/api/productos');
revisar(productos.status === 200, 'GET /api/productos responde 200', productos);
revisar(Array.isArray(productos.datos) && productos.datos.length >= 6, 'hay productos de ejemplo', productos.datos?.length);

const nombre = `PRODUCTO PRUEBA ${Date.now()}`;
const creado = await pedir('POST', '/api/productos', {
  nombre,
  marca: 'Proveedor de prueba',
  descripcion: 'Producto temporal de la prueba de humo.',
  precio: 12.5,
  stockMinimo: 2,
  stockMaximo: 20,
  cantidadInicial: 10,
});
revisar(creado.status === 201, 'se crea un producto', creado);
const productoId = creado.datos?.id;
revisar(creado.datos?.cantidad === 10, 'el producto nace con 10 piezas', creado.datos);

const minimo = await pedir('PATCH', `/api/productos/${productoId}/stock-minimo`, { stockMinimo: 3 });
revisar(minimo.status === 200 && minimo.datos?.stockMinimo === 3, 'se actualiza el stock mínimo', minimo);

const surtido = await pedir('POST', '/api/surtidos', {
  proveedorId: productos.datos?.[0]?.proveedorId ?? 1,
  usuarioId: cajaId,
  medioPago: 'EFECTIVO',
  lineas: [{ productoId, cantidad: 5, costoUnitario: 8 }],
});
revisar(surtido.status === 201, 'se registra un surtido', surtido);

const surtidoEditado = await pedir('PUT', `/api/surtidos/${surtido.datos?.id}`, {
  proveedorId: surtido.datos?.proveedorId,
  lineas: [{ productoId, cantidad: 6, costoUnitario: 8 }],
});
revisar(surtidoEditado.status === 200, 'se edita un surtido', surtidoEditado);

const baja = await pedir('POST', `/api/productos/${productoId}/baja`, { tipo: 'PARCIAL', cantidad: 2 });
revisar(baja.status === 200 && baja.datos?.cantidad === 14, 'se da de baja parcial', baja);

const temporal = await pedir('POST', `/api/productos/${productoId}/baja-temporal`, {});
revisar(temporal.status === 200 && temporal.datos?.activo === false, 'se desactiva temporalmente', temporal);

const reactivado = await pedir('POST', `/api/productos/${productoId}/reactivar`, {});
revisar(reactivado.status === 200 && reactivado.datos?.activo === true, 'se reactiva el producto', reactivado);

const proveedorNuevo = await pedir('POST', '/api/proveedores', { nombre: `PROVEEDOR PRUEBA ${Date.now()}` });
revisar(proveedorNuevo.status === 201, 'se crea un proveedor', proveedorNuevo);

const proveedorBorrado = await pedir('DELETE', `/api/proveedores/${proveedorNuevo.datos?.id}`);
revisar(proveedorBorrado.status === 200, 'se elimina un proveedor sin productos', proveedorBorrado);

// ---------------------------------------------------------------------------
console.log('\nVentas y caja');
const venta = await pedir('POST', '/api/ventas', {
  usuarioId: cajaId,
  medioPago: 'EFECTIVO',
  lineas: [{ productoId, cantidad: 2 }],
});
revisar(venta.status === 201, 'se registra una venta', venta);
revisar(venta.datos?.total === 25, 'el total de la venta es 25', venta.datos);

const ventas = await pedir('GET', `/api/ventas?fecha=${fechaLocal()}`);
revisar(ventas.status === 200, 'GET /api/ventas responde 200', ventas);
revisar(
  Array.isArray(ventas.datos) && ventas.datos.some((v) => v.id === venta.datos?.id),
  'la venta aparece en el día',
  ventas.datos,
);

const caja = await pedir('GET', `/api/caja/actual?usuarioId=${cajaId}`);
revisar(caja.status === 200, 'GET /api/caja/actual responde 200', caja);
revisar(caja.datos?.totalVentas >= 25, 'la caja acumula la venta', caja.datos?.totalVentas);

const pago = await pedir('POST', '/api/caja/pagos', {
  usuarioId: cajaId,
  medioPago: 'TARJETA',
  total: 30,
});
revisar(pago.status === 201, 'se registra un pago', pago);

const cierre = await pedir('POST', '/api/caja/cerrar', { usuarioId: cajaId });
revisar(cierre.status === 200, 'se cierra el corte', cierre);
revisar(cierre.datos?.efectivoContado >= 0, 'el corte reporta efectivo contado', cierre.datos);

// ---------------------------------------------------------------------------
console.log('\nReportes y permisos');
const ahora = new Date(Date.now() - 6 * 3600 * 1000);
const reporte = await pedir(
  'GET',
  `/api/reportes?periodo=${meses[ahora.getUTCMonth()]}&anio=${ahora.getUTCFullYear()}`,
);
revisar(reporte.status === 200, 'GET /api/reportes responde 200', reporte);
revisar(Array.isArray(reporte.datos?.topProductos), 'el reporte trae productos vendidos', reporte.datos);

const usuarios = await pedir('GET', `/api/usuarios?solicitanteId=${loginDemo.datos?.id}`);
revisar(usuarios.status === 403, 'la administración de usuarios está bloqueada', usuarios);

const usuarioNuevo = await pedir('POST', '/api/usuarios', {
  solicitanteId: loginDemo.datos?.id,
  usuario: 'intruso',
  contrasena: 'intruso123',
  nombreCompleto: 'Intruso',
  rol: 'SUPERUSUARIO',
});
revisar(usuarioNuevo.status === 403, 'no se pueden crear usuarios en la demo', usuarioNuevo);

const borrado = await pedir('DELETE', `/api/productos/${productoId}`);
revisar(borrado.status === 200, 'se elimina el producto de prueba', borrado);

// Límite de intentos (opcional: deja la IP bloqueada un minuto).
if (process.argv.includes('--limite')) {
  console.log('\nLímite de intentos');
  let ultimo = 0;
  let bloqueado = false;
  for (let i = 0; i < 25; i += 1) {
    ultimo = (await pedir('POST', '/api/auth/login', { usuario: 'demo', contrasena: 'nope' })).status;
    if (ultimo === 429) {
      bloqueado = true;
      break;
    }
  }
  revisar(bloqueado, 'se bloquea tras demasiados intentos (429)', ultimo);
}

// ---------------------------------------------------------------------------
console.log('');
if (fallos === 0) {
  console.log('TODO CORRECTO');
  process.exit(0);
} else {
  console.log(`${fallos} prueba(s) fallaron`);
  process.exit(1);
}
