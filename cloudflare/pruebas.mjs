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
console.log('\nHistorial de cortes');
const cortes = await pedir('GET', '/api/cortes');
revisar(cortes.status === 200, 'GET /api/cortes responde 200', cortes);
revisar(Array.isArray(cortes.datos) && cortes.datos.length >= 1, 'hay cortes cerrados', cortes.datos);
const corteReciente = Array.isArray(cortes.datos)
  ? cortes.datos.find((c) => c.id === cierre.datos?.id) || cortes.datos[0]
  : null;
revisar(
  corteReciente?.id === cierre.datos?.id,
  'el corte recién cerrado aparece primero',
  corteReciente,
);
revisar(
  corteReciente?.efectivoContado !== null && corteReciente?.efectivoContado !== undefined,
  'el historial incluye el arqueo',
  corteReciente,
);

const detalleCorte = await pedir('GET', `/api/cortes/${cierre.datos?.id}`);
revisar(detalleCorte.status === 200, 'GET /api/cortes/:id responde 200', detalleCorte);
revisar(Array.isArray(detalleCorte.datos?.ventas), 'el detalle trae ventas', detalleCorte.datos);
const ventaDetalle = detalleCorte.datos?.ventas?.find((v) => v.id === venta.datos?.id);
revisar(!!ventaDetalle, 'el detalle incluye la venta de prueba', detalleCorte.datos?.ventas);
revisar(
  ventaDetalle?.lineas?.[0]?.productoId === productoId &&
    ventaDetalle?.lineas?.[0]?.cantidad === 2 &&
    ventaDetalle?.lineas?.[0]?.precioUnitario === 12.5,
  'la venta trae producto, cantidad y precio',
  ventaDetalle,
);

const corteFantasma = await pedir('GET', '/api/cortes/999999');
revisar(corteFantasma.status === 404, 'un corte inexistente responde 404', corteFantasma);

// ---------------------------------------------------------------------------
console.log('\nFiltros, devoluciones y cancelaciones');
const ventaDevolucion = await pedir('POST', '/api/ventas', {
  usuarioId: cajaId,
  medioPago: 'EFECTIVO',
  lineas: [{ productoId, cantidad: 3 }],
});
revisar(ventaDevolucion.status === 201, 'se registra una venta para devolver', ventaDevolucion);

const busqueda = await pedir(
  'GET',
  `/api/ventas?texto=${ventaDevolucion.datos?.id}&estado=TODAS`,
);
revisar(
  busqueda.status === 200 &&
    Array.isArray(busqueda.datos) &&
    busqueda.datos.some((v) => v.id === ventaDevolucion.datos?.id),
  'la búsqueda por folio encuentra la venta',
  busqueda.datos,
);

const porMedio = await pedir(
  'GET',
  `/api/ventas?texto=${ventaDevolucion.datos?.id}&medio=EFECTIVO&estado=COMPLETADA`,
);
revisar(
  porMedio.status === 200 &&
    porMedio.datos?.length >= 1 &&
    porMedio.datos.every(
      (v) => v.medioPago === 'EFECTIVO' && v.estado === 'COMPLETADA',
    ),
  'los filtros de medio y estado se combinan',
  porMedio.datos,
);

const fechaInvalida = await pedir('GET', '/api/ventas?desde=2026-13-99');
revisar(fechaInvalida.status === 400, 'una fecha imposible responde 400', fechaInvalida);

const exceso = await pedir('POST', `/api/ventas/${ventaDevolucion.datos?.id}/devolucion`, {
  usuarioId: cajaId,
  motivo: 'Prueba de cantidad excedida',
  lineas: [{ productoId, cantidad: 99 }],
});
revisar(exceso.status === 409, 'no se puede devolver más de lo vendido', exceso);

const devolucion = await pedir('POST', `/api/ventas/${ventaDevolucion.datos?.id}/devolucion`, {
  usuarioId: cajaId,
  motivo: 'Producto defectuoso',
  lineas: [{ productoId, cantidad: 1 }],
});
revisar(devolucion.status === 201, 'se registra una devolución parcial', devolucion);
revisar(
  devolucion.datos?.venta?.estado === 'PARCIAL' &&
    devolucion.datos?.venta?.devuelto === 12.5,
  'la venta queda con devolución parcial',
  devolucion.datos?.venta,
);

const ventaActualizada = await pedir('GET', `/api/ventas/${ventaDevolucion.datos?.id}`);
revisar(
  ventaActualizada.datos?.estado === 'PARCIAL' &&
    ventaActualizada.datos?.devueltoPorProducto?.[productoId] === 1,
  'el detalle conserva las piezas devueltas',
  ventaActualizada.datos,
);

const cancelacion = await pedir('POST', `/api/ventas/${ventaDevolucion.datos?.id}/cancelar`, {
  usuarioId: cajaId,
  motivo: 'Cancelación de prueba',
});
revisar(cancelacion.status === 201, 'se cancela el saldo de la venta', cancelacion);
revisar(
  cancelacion.datos?.venta?.estado === 'CANCELADA' &&
    cancelacion.datos?.venta?.devuelto === 37.5,
  'la venta queda cancelada y con el reembolso total',
  cancelacion.datos?.venta,
);

const dobleCancelacion = await pedir(
  'POST',
  `/api/ventas/${ventaDevolucion.datos?.id}/cancelar`,
  { usuarioId: cajaId, motivo: 'Repetida' },
);
revisar(dobleCancelacion.status === 409, 'una venta cancelada no se cancela dos veces', dobleCancelacion);

const devolverCancelada = await pedir(
  'POST',
  `/api/ventas/${ventaDevolucion.datos?.id}/devolucion`,
  { usuarioId: cajaId, motivo: 'Repetida', lineas: [{ productoId, cantidad: 1 }] },
);
revisar(devolverCancelada.status === 409, 'una venta cancelada no admite devoluciones', devolverCancelada);

// El registro deja una cuenta en la demo; se prueba solo con --registro.
if (process.argv.includes('--registro')) {
  console.log('\nRegistro de usuarios');
  const nuevoUsuario = `prueba.${Date.now()}`;
  const registro = await pedir('POST', '/api/auth/registro', {
    usuario: nuevoUsuario,
    contrasena: 'prueba123',
    nombreCompleto: 'Cuenta de prueba',
  });
  revisar(registro.status === 201, 'POST /api/auth/registro crea la cuenta', registro);
  revisar(registro.datos?.rol === 'USUARIO', 'la cuenta nueva es USUARIO', registro.datos);

  const duplicado = await pedir('POST', '/api/auth/registro', {
    usuario: nuevoUsuario,
    contrasena: 'prueba123',
    nombreCompleto: 'Cuenta de prueba',
  });
  revisar(duplicado.status === 409, 'un usuario repetido responde 409', duplicado);

  const loginNuevo = await pedir('POST', '/api/auth/login', {
    usuario: nuevoUsuario,
    contrasena: 'prueba123',
  });
  revisar(loginNuevo.status === 200, 'la cuenta nueva inicia sesión', loginNuevo);

  const corto = await pedir('POST', '/api/auth/registro', {
    usuario: `x${Date.now()}`,
    contrasena: '123',
    nombreCompleto: 'Clave corta',
  });
  revisar(corto.status === 400, 'rechaza contraseñas de menos de 6 caracteres', corto);
  console.log(`  nota: se creó la cuenta ${nuevoUsuario}; bórrala con wrangler si hace falta.`);
}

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
