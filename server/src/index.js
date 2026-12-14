import http from 'node:http';
import { db, demoMode, hashPassword, transaction, verifyPassword } from './db.js';

const PORT = Number(process.env.PORT || 3000);
const MAX_BODY_BYTES = 1_000_000;
const LOGIN_WINDOW_MS = 60_000;
const LOGIN_MAX_INTENTOS = 20;
const REGISTRO_MAX_INTENTOS = 10;
const MAX_CUENTAS = 300;

/** Intentos de login por IP para frenar el spam en la demo pública. */
const intentosLogin = new Map();

function ipCliente(req) {
  const forwarded = req.headers['x-forwarded-for'];
  if (typeof forwarded === 'string' && forwarded.trim()) {
    return forwarded.split(',')[0].trim();
  }
  return req.socket.remoteAddress || 'desconocida';
}

function limitarLogin(req) {
  const ahora = Date.now();
  const ip = ipCliente(req);
  const registro = intentosLogin.get(ip);
  if (!registro || ahora - registro.inicio > LOGIN_WINDOW_MS) {
    intentosLogin.set(ip, { inicio: ahora, total: 1 });
    return;
  }
  registro.total += 1;
  if (registro.total > LOGIN_MAX_INTENTOS) {
    throw new HttpError(429, 'Demasiados intentos de acceso. Espera un minuto.');
  }
}

/** Limita cuántas cuentas nuevas puede crear una misma IP en un minuto. */
function limitarRegistro(req) {
  const ahora = Date.now();
  const ip = `registro:${ipCliente(req)}`;
  const registro = intentosLogin.get(ip);
  if (!registro || ahora - registro.inicio > LOGIN_WINDOW_MS) {
    intentosLogin.set(ip, { inicio: ahora, total: 1 });
    return;
  }
  registro.total += 1;
  if (registro.total > REGISTRO_MAX_INTENTOS) {
    throw new HttpError(429, 'Demasiados registros. Espera un minuto.');
  }
}

const limpiezaIntentos = setInterval(() => {
  const ahora = Date.now();
  for (const [ip, registro] of intentosLogin) {
    if (ahora - registro.inicio > LOGIN_WINDOW_MS * 5) intentosLogin.delete(ip);
  }
}, LOGIN_WINDOW_MS);
limpiezaIntentos.unref();


const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET,POST,PUT,PATCH,DELETE,OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
};

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

function send(res, status, data) {
  const body = JSON.stringify(data);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
    'Cache-Control': 'no-store',
    'X-Content-Type-Options': 'nosniff',
    ...CORS_HEADERS,
  });
  res.end(body);
}

function sendError(res, error) {
  const status = error instanceof HttpError ? error.status : 500;
  if (status >= 500) console.error(error);
  send(res, status, { error: error.message || 'Error interno del servidor' });
}

async function readJson(req) {
  const chunks = [];
  let total = 0;
  for await (const chunk of req) {
    total += chunk.length;
    if (total > MAX_BODY_BYTES) {
      throw new HttpError(413, 'La petición es demasiado grande');
    }
    chunks.push(chunk);
  }
  if (chunks.length === 0) return {};
  const raw = Buffer.concat(chunks).toString('utf8');
  if (!raw.trim()) return {};
  try {
    return JSON.parse(raw);
  } catch {
    throw new HttpError(400, 'El cuerpo de la petición no es JSON válido');
  }
}

function normalizar(texto) {
  return String(texto || '')
    .trim()
    .replace(/\s+/g, ' ')
    .toUpperCase();
}

function fechaLocal(date = new Date()) {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

function formatFecha(iso) {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return String(iso || '');
  const pad = (n) => String(n).padStart(2, '0');
  return `${pad(date.getDate())}/${pad(date.getMonth() + 1)}/${date.getFullYear()} - ${pad(date.getHours())}:${pad(date.getMinutes())} HRS`;
}

/** Valida una fecha de filtro con formato AAAA-MM-DD y calendario real. */
function validarFecha(valor, campo) {
  const texto = String(valor || '');
  if (!/^\d{4}-\d{2}-\d{2}$/.test(texto)) {
    throw new HttpError(400, `El campo "${campo}" debe tener el formato AAAA-MM-DD`);
  }
  const [anio, mes, dia] = texto.split('-').map(Number);
  const fecha = new Date(Date.UTC(anio, mes - 1, dia));
  if (
    fecha.getUTCFullYear() !== anio ||
    fecha.getUTCMonth() !== mes - 1 ||
    fecha.getUTCDate() !== dia
  ) {
    throw new HttpError(400, `El campo "${campo}" no es una fecha válida`);
  }
  return texto;
}

/** Lee un límite de resultados entre 1 y 200. */
function leerLimite(url, defecto = 100) {
  const solicitado = Number(url.searchParams.get('limite') || defecto);
  if (!Number.isFinite(solicitado)) return defecto;
  return Math.min(Math.max(Math.trunc(solicitado), 1), 200);
}

function requireString(value, field, max = 200) {
  const text = String(value || '').trim();
  if (!text) throw new HttpError(400, `El campo "${field}" es obligatorio`);
  if (text.length > max) throw new HttpError(400, `El campo "${field}" excede ${max} caracteres`);
  return text;
}

function requireNumber(value, field) {
  const number = Number(value);
  if (!Number.isFinite(number)) throw new HttpError(400, `El campo "${field}" debe ser numérico`);
  return number;
}

function requireInt(value, field, min = 0) {
  const number = Number(value);
  if (!Number.isInteger(number) || number < min) {
    throw new HttpError(400, `El campo "${field}" debe ser un entero mayor o igual a ${min}`);
  }
  return number;
}

function getMetodoNombre(id) {
  const row = db.prepare('SELECT Nombre FROM Metodo_Pago WHERE ID_Metodo_Pago = ?').get(id);
  return row ? row.Nombre : 'EFECTIVO';
}

function getMetodoId(nombre) {
  const buscado = normalizar(nombre || 'EFECTIVO');
  const row = db.prepare('SELECT ID_Metodo_Pago FROM Metodo_Pago WHERE Nombre = ?').get(buscado);
  if (row) return row.ID_Metodo_Pago;
  const efectivo = db.prepare('SELECT ID_Metodo_Pago FROM Metodo_Pago WHERE Nombre = ?').get('EFECTIVO');
  return efectivo ? efectivo.ID_Metodo_Pago : 1;
}

function mapUsuario(row) {
  return {
    id: row.ID_Usuario,
    usuario: row.Nombre_Usuario,
    nombreCompleto: row.Nombre_Completo,
    rol: row.Rol,
  };
}

/** Exige que el usuario solicitante exista y sea SUPERUSUARIO. */
function requireSuperusuario(solicitanteId) {
  if (demoMode) {
    throw new HttpError(403, 'La administración de usuarios no está disponible en la demo pública');
  }
  const solicitante = db
    .prepare('SELECT * FROM Usuario WHERE ID_Usuario = ?')
    .get(solicitanteId);
  if (!solicitante) throw new HttpError(401, 'Usuario solicitante no existe');
  if (solicitante.Rol !== 'SUPERUSUARIO') {
    throw new HttpError(403, 'Solo el superusuario puede administrar usuarios');
  }
  return solicitante;
}

const PRODUCTO_SELECT = `
  SELECT p.*, pr.Nombre AS Proveedor_Nombre
  FROM Producto p
  LEFT JOIN Proveedor pr ON pr.ID_Proveedor = p.ID_Proveedor
`;

function mapProducto(row) {
  return {
    id: row.ID_Producto,
    proveedorId: row.ID_Proveedor,
    nombre: row.Nombre,
    marca: row.Proveedor_Nombre || 'SIN MARCA',
    descripcion: row.Descripcion || '',
    precio: Number(row.Precio_Venta || 0),
    cantidad: Number(row.Existencia || 0),
    stockMinimo: Number(row.Stock_Minimo || 0),
    stockMaximo: Number(row.Stock_Maximo || 0),
    activo: Boolean(row.Activo),
  };
}

function listProductos() {
  return db
    .prepare(`${PRODUCTO_SELECT} WHERE p.Eliminado = 0 ORDER BY p.Nombre`)
    .all()
    .map(mapProducto);
}

function getProducto(id) {
  const row = db
    .prepare(`${PRODUCTO_SELECT} WHERE p.ID_Producto = ? AND p.Eliminado = 0`)
    .get(id);
  if (!row) throw new HttpError(404, 'Producto no encontrado');
  return mapProducto(row);
}

function getVentaRow(id) {
  return db
    .prepare(`
      SELECT v.*, m.Nombre AS Metodo_Nombre
      FROM Venta v
      LEFT JOIN Metodo_Pago m ON m.ID_Metodo_Pago = v.ID_Metodo_Pago
      WHERE v.ID_Venta = ?
    `)
    .get(id);
}

/** Movimientos de devolución o cancelación ligados a una venta original. */
function movimientosDeVenta(ventaId) {
  return db
    .prepare(`
      SELECT Concepto, Total, Motivo
      FROM Venta
      WHERE ID_Venta_Origen = ?
      ORDER BY ID_Venta
    `)
    .all(ventaId);
}

/** Cantidad ya devuelta de cada producto de una venta. */
function devueltosPorProducto(ventaId) {
  const filas = db
    .prepare(`
      SELECT dv.ID_Producto, SUM(-dv.Cantidad) AS cantidad
      FROM Detalle_Venta dv
      JOIN Venta v ON v.ID_Venta = dv.ID_Venta
      WHERE v.ID_Venta_Origen = ?
        AND v.Concepto IN ('DEVOLUCION', 'CANCELACION')
      GROUP BY dv.ID_Producto
    `)
    .all(ventaId);
  return Object.fromEntries(
    filas.map((fila) => [fila.ID_Producto, Number(fila.cantidad || 0)]),
  );
}

function estadoVenta(movimientos) {
  if (movimientos.some((movimiento) => movimiento.Concepto === 'CANCELACION')) {
    return 'CANCELADA';
  }
  if (movimientos.some((movimiento) => movimiento.Concepto === 'DEVOLUCION')) {
    return 'PARCIAL';
  }
  return 'COMPLETADA';
}

function mapVenta(row) {
  const detalles = db
    .prepare(`
      SELECT dv.*, p.Nombre AS Producto_Nombre
      FROM Detalle_Venta dv
      JOIN Producto p ON p.ID_Producto = dv.ID_Producto
      WHERE dv.ID_Venta = ?
      ORDER BY p.Nombre
    `)
    .all(row.ID_Venta);
  const movimientos = movimientosDeVenta(row.ID_Venta);
  const devuelto = movimientos.reduce(
    (suma, movimiento) => suma + Math.max(0, -Number(movimiento.Total || 0)),
    0,
  );
  const motivo =
    [...movimientos].reverse().find((movimiento) => movimiento.Motivo)?.Motivo || null;
  return {
    id: row.ID_Venta,
    folio: row.ID_Venta,
    fecha: row.Fecha_Hora,
    medioPago: row.Metodo_Nombre || getMetodoNombre(row.ID_Metodo_Pago),
    concepto: row.Concepto || 'VENTA',
    estado: estadoVenta(movimientos),
    total: Number(row.Total || 0),
    devuelto,
    motivo,
    devueltoPorProducto: devueltosPorProducto(row.ID_Venta),
    lineas: detalles.map((detalle) => ({
      productoId: detalle.ID_Producto,
      producto: detalle.Producto_Nombre,
      cantidad: detalle.Cantidad,
      precioUnitario: Number(detalle.Precio_Unitario || 0),
    })),
  };
}

/** Devuelve las líneas originales de una venta con su precio de cobro. */
function lineasOriginales(ventaId) {
  return db
    .prepare(`
      SELECT dv.ID_Producto, dv.Cantidad, dv.Precio_Unitario,
             p.Nombre AS Producto_Nombre
      FROM Detalle_Venta dv
      JOIN Producto p ON p.ID_Producto = dv.ID_Producto
      WHERE dv.ID_Venta = ?
      ORDER BY p.Nombre
    `)
    .all(ventaId)
    .map((fila) => ({
      productoId: fila.ID_Producto,
      producto: fila.Producto_Nombre,
      cantidad: Number(fila.Cantidad || 0),
      precioUnitario: Number(fila.Precio_Unitario || 0),
    }));
}

/**
 * Inserta un movimiento negativo (devolución o cancelación) en el corte
 * abierto, devuelve el stock y conserva la venta original intacta.
 */
function registrarMovimientoVenta({
  ventaOriginal,
  concepto,
  motivo,
  usuarioId,
  lineas,
}) {
  const total = lineas.reduce(
    (suma, linea) => suma + linea.cantidad * linea.precioUnitario,
    0,
  );
  const corte = getOrCreateOpenCorte(usuarioId);
  const info = db
    .prepare(`
      INSERT INTO Venta
        (Fecha_Hora, Total, ID_Metodo_Pago, ID_Usuario, ID_Corte,
         Concepto, ID_Venta_Origen, Motivo)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    `)
    .run(
      new Date().toISOString(),
      -total,
      ventaOriginal.ID_Metodo_Pago,
      usuarioId,
      corte.ID_Corte,
      concepto,
      ventaOriginal.ID_Venta,
      motivo,
    );
  const ventaId = info.lastInsertRowid;
  const insertDetalle = db.prepare(`
    INSERT INTO Detalle_Venta (ID_Venta, ID_Producto, Cantidad, Precio_Unitario)
    VALUES (?, ?, ?, ?)
  `);
  const sumarStock = db.prepare(
    'UPDATE Producto SET Existencia = Existencia + ? WHERE ID_Producto = ?',
  );
  for (const linea of lineas) {
    insertDetalle.run(ventaId, linea.productoId, -linea.cantidad, linea.precioUnitario);
    sumarStock.run(linea.cantidad, linea.productoId);
  }
  return ventaId;
}

function mapSurtido(row) {
  const detalles = db
    .prepare(`
      SELECT ds.*, p.Nombre AS Producto_Nombre
      FROM Detalle_Surtido ds
      JOIN Producto p ON p.ID_Producto = ds.ID_Producto
      WHERE ds.ID_Surtido = ?
      ORDER BY p.Nombre
    `)
    .all(row.ID_Surtido);
  const lineas = detalles.map((detalle) => ({
    productoId: detalle.ID_Producto,
    producto: detalle.Producto_Nombre,
    cantidad: detalle.Cantidad,
    costoUnitario: Number(detalle.Costo_Unitario || 0),
  }));
  return {
    id: row.ID_Surtido,
    proveedorId: row.ID_Proveedor,
    nombre: row.Proveedor_Nombre,
    fecha: formatFecha(row.Fecha_Hora),
    fechaIso: row.Fecha_Hora,
    productos: lineas.map((linea) => linea.producto).join('\n'),
    total: Number(row.Total || 0),
    lineas,
  };
}

function computeCorteTotales(corteId) {
  const totales = {};
  const conteos = {};
  for (const metodo of db.prepare('SELECT Nombre FROM Metodo_Pago ORDER BY ID_Metodo_Pago').all()) {
    totales[metodo.Nombre] = 0;
    conteos[metodo.Nombre] = 0;
  }
  const filas = db
    .prepare(`
      SELECT ID_Metodo_Pago,
             SUM(CASE WHEN Total > 0 THEN 1 ELSE 0 END) AS num,
             COALESCE(SUM(Total), 0) AS total
      FROM Venta
      WHERE ID_Corte = ?
      GROUP BY ID_Metodo_Pago
    `)
    .all(corteId);
  let numPagos = 0;
  let totalVentas = 0;
  for (const fila of filas) {
    const nombre = getMetodoNombre(fila.ID_Metodo_Pago);
    totales[nombre] = Number(fila.total || 0);
    conteos[nombre] = Number(fila.num || 0);
    numPagos += fila.num;
    totalVentas += Number(fila.total || 0);
  }
  return { totales, conteos, numPagos, totalVentas };
}

function mapCorte(row) {
  const { totales, conteos, numPagos, totalVentas } = computeCorteTotales(row.ID_Corte);
  const limite = row.Fecha_Hora_Cierre || new Date().toISOString();
  const totalSurtidos = Number(
    db
      .prepare(`
        SELECT COALESCE(SUM(Total), 0) AS total
        FROM Surtido
        WHERE Fecha_Hora >= ? AND Fecha_Hora <= ?
      `)
      .get(row.Fecha_Hora_Apertura, limite).total || 0,
  );
  const efectivoEsperado = Number(row.Fondo_Inicial || 0) + Number(totales.EFECTIVO || 0);
  return {
    id: row.ID_Corte,
    fecha: row.Fecha,
    apertura: row.Fecha_Hora_Apertura,
    cierre: row.Fecha_Hora_Cierre,
    fondoInicial: Number(row.Fondo_Inicial || 0),
    totalesPorMedio: totales,
    conteoPorMedio: conteos,
    numPagos,
    totalVentas,
    totalSurtidos,
    saldo: totalVentas - totalSurtidos,
    efectivoEsperado,
    efectivoContado:
      row.Efectivo_Contado === null || row.Efectivo_Contado === undefined
        ? null
        : Number(row.Efectivo_Contado),
  };
}

function mapCorteHistorial(row, totalesPorMedio, conteoPorMedio, numPagos) {
  const totalVentas = Number(row.Total_Ventas || 0);
  const totalSurtidos = Number(row.Total_Surtidos || 0);
  const efectivoEsperado =
    Number(row.Fondo_Inicial || 0) + Number(totalesPorMedio.EFECTIVO || 0);
  const efectivoContado =
    row.Efectivo_Contado === null || row.Efectivo_Contado === undefined
      ? null
      : Number(row.Efectivo_Contado);
  return {
    id: row.ID_Corte,
    fecha: row.Fecha,
    apertura: row.Fecha_Hora_Apertura,
    cierre: row.Fecha_Hora_Cierre,
    fondoInicial: Number(row.Fondo_Inicial || 0),
    totalesPorMedio,
    conteoPorMedio,
    numPagos,
    totalVentas,
    totalSurtidos,
    saldo: totalVentas - totalSurtidos,
    efectivoEsperado,
    efectivoContado,
    diferencia:
      efectivoContado === null ? null : efectivoContado - efectivoEsperado,
    usuario: row.Usuario_Nombre || '',
  };
}

/** Lista los cortes cerrados, del más reciente al más antiguo. */
function listarCortes(limite) {
  const filasCorte = db
    .prepare(`
      SELECT c.*, u.Nombre_Completo AS Usuario_Nombre
      FROM Corte_Caja c
      LEFT JOIN Usuario u ON u.ID_Usuario = c.ID_Usuario
      WHERE c.Estado = 'CERRADO'
      ORDER BY c.Fecha_Hora_Apertura DESC, c.ID_Corte DESC
      LIMIT ?
    `)
    .all(limite);
  if (filasCorte.length === 0) return [];

  const metodos = db
    .prepare('SELECT Nombre FROM Metodo_Pago ORDER BY ID_Metodo_Pago')
    .all()
    .map((metodo) => metodo.Nombre);
  const filasTotales = db
    .prepare(`
      SELECT c.ID_Corte, m.Nombre AS metodo,
             SUM(CASE WHEN v.Total > 0 THEN 1 ELSE 0 END) AS num,
             COALESCE(SUM(v.Total), 0) AS total
      FROM (
        SELECT ID_Corte FROM Corte_Caja
        WHERE Estado = 'CERRADO'
        ORDER BY Fecha_Hora_Apertura DESC, ID_Corte DESC
        LIMIT ?
      ) c
      LEFT JOIN Venta v ON v.ID_Corte = c.ID_Corte
      LEFT JOIN Metodo_Pago m ON m.ID_Metodo_Pago = v.ID_Metodo_Pago
      GROUP BY c.ID_Corte, m.Nombre
    `)
    .all(limite);

  const totalesPorCorte = new Map();
  for (const fila of filasTotales) {
    if (!fila.metodo) continue;
    const actual = totalesPorCorte.get(fila.ID_Corte) || {
      totales: {},
      conteos: {},
      numPagos: 0,
    };
    actual.totales[fila.metodo] = Number(fila.total || 0);
    actual.conteos[fila.metodo] = Number(fila.num || 0);
    actual.numPagos += Number(fila.num || 0);
    totalesPorCorte.set(fila.ID_Corte, actual);
  }

  return filasCorte.map((row) => {
    const datos = totalesPorCorte.get(row.ID_Corte) || {
      totales: {},
      conteos: {},
      numPagos: 0,
    };
    const totales = Object.fromEntries(metodos.map((nombre) => [nombre, 0]));
    for (const [metodo, total] of Object.entries(datos.totales)) {
      totales[metodo] = total;
    }
    const conteos = Object.fromEntries(metodos.map((nombre) => [nombre, 0]));
    for (const [metodo, num] of Object.entries(datos.conteos)) {
      conteos[metodo] = num;
    }
    return mapCorteHistorial(row, totales, conteos, datos.numPagos);
  });
}

/** Devuelve un corte con el detalle de todas sus ventas. */
function detalleCorte(id) {
  const row = db
    .prepare(`
      SELECT c.*, u.Nombre_Completo AS Usuario_Nombre
      FROM Corte_Caja c
      LEFT JOIN Usuario u ON u.ID_Usuario = c.ID_Usuario
      WHERE c.ID_Corte = ?
    `)
    .get(id);
  if (!row) throw new HttpError(404, 'Corte no encontrado');

  const filasVenta = db
    .prepare(`
      SELECT v.ID_Venta, v.Fecha_Hora, v.Total, v.Concepto, v.ID_Metodo_Pago,
             v.ID_Venta_Origen, v.Motivo,
             m.Nombre AS Metodo_Nombre,
             dv.ID_Producto, dv.Cantidad, dv.Precio_Unitario,
             p.Nombre AS Producto_Nombre
      FROM Venta v
      LEFT JOIN Metodo_Pago m ON m.ID_Metodo_Pago = v.ID_Metodo_Pago
      LEFT JOIN Detalle_Venta dv ON dv.ID_Venta = v.ID_Venta
      LEFT JOIN Producto p ON p.ID_Producto = dv.ID_Producto
      WHERE v.ID_Corte = ?
      ORDER BY v.Fecha_Hora ASC, v.ID_Venta ASC, p.Nombre
    `)
    .all(id);

  const ventas = new Map();
  for (const fila of filasVenta) {
    let venta = ventas.get(fila.ID_Venta);
    if (!venta) {
      venta = {
        id: fila.ID_Venta,
        folio: fila.ID_Venta,
        fecha: fila.Fecha_Hora,
        medioPago: fila.Metodo_Nombre || getMetodoNombre(fila.ID_Metodo_Pago),
        concepto: fila.Concepto || 'VENTA',
        ventaOrigen: fila.ID_Venta_Origen,
        motivo: fila.Motivo || null,
        total: Number(fila.Total || 0),
        lineas: [],
      };
      ventas.set(fila.ID_Venta, venta);
    }
    if (fila.ID_Producto !== null && fila.ID_Producto !== undefined) {
      venta.lineas.push({
        productoId: fila.ID_Producto,
        producto: fila.Producto_Nombre,
        cantidad: fila.Cantidad,
        precioUnitario: Number(fila.Precio_Unitario || 0),
      });
    }
  }

  return {
    ...mapCorte(row),
    usuario: row.Usuario_Nombre || '',
    ventas: [...ventas.values()],
  };
}

function getOpenCorte() {
  return db
    .prepare("SELECT * FROM Corte_Caja WHERE Estado = 'ABIERTO' ORDER BY ID_Corte DESC LIMIT 1")
    .get();
}

function getOrCreateOpenCorte(usuarioId = 1) {
  let corte = getOpenCorte();
  if (!corte) {
    const ahora = new Date().toISOString();
    const info = db
      .prepare(`
        INSERT INTO Corte_Caja
          (ID_Usuario, Fecha, Fecha_Hora_Apertura, Fondo_Inicial, Estado)
        VALUES (?, ?, ?, 500, 'ABIERTO')
      `)
      .run(usuarioId, fechaLocal(), ahora);
    corte = db.prepare('SELECT * FROM Corte_Caja WHERE ID_Corte = ?').get(info.lastInsertRowid);
  }
  return corte;
}

function getCaja(usuarioId = 1) {
  const corte = getOrCreateOpenCorte(usuarioId);
  const ventas = db
    .prepare('SELECT * FROM Venta WHERE ID_Corte = ? ORDER BY Fecha_Hora ASC')
    .all(corte.ID_Corte);
  const pagos = ventas.map((venta) => ({
    id: venta.ID_Venta,
    folio: venta.ID_Venta,
    fecha: venta.Fecha_Hora,
    medio: getMetodoNombre(venta.ID_Metodo_Pago),
    total: Number(venta.Total || 0),
    concepto: venta.Concepto || 'VENTA',
    recibido: null,
    referencia: null,
    esCredito: false,
  }));
  const { totales, numPagos, totalVentas } = computeCorteTotales(corte.ID_Corte);
  const totalSurtidos = Number(
    db
      .prepare('SELECT COALESCE(SUM(Total), 0) AS total FROM Surtido WHERE Fecha_Hora >= ?')
      .get(corte.Fecha_Hora_Apertura).total || 0,
  );
  const ultimoCorte = db
    .prepare("SELECT * FROM Corte_Caja WHERE Estado = 'CERRADO' ORDER BY ID_Corte DESC LIMIT 1")
    .get();
  return {
    id: corte.ID_Corte,
    fondoInicial: Number(corte.Fondo_Inicial || 0),
    apertura: corte.Fecha_Hora_Apertura,
    pagos,
    totalesPorMedio: totales,
    numPagos,
    totalVentas,
    totalSurtidos,
    saldo: totalVentas - totalSurtidos,
    efectivoEsperado: Number(corte.Fondo_Inicial || 0) + Number(totales.EFECTIVO || 0),
    ultimoCorte: ultimoCorte ? mapCorte(ultimoCorte) : null,
  };
}

function buscarOCrearProveedor(nombre) {
  const limpio = normalizar(nombre);
  if (!limpio) return null;
  let row = db.prepare('SELECT * FROM Proveedor WHERE Nombre = ?').get(limpio);
  if (!row) {
    const info = db.prepare('INSERT INTO Proveedor (Nombre) VALUES (?)').run(limpio);
    row = db.prepare('SELECT * FROM Proveedor WHERE ID_Proveedor = ?').get(info.lastInsertRowid);
  }
  return row;
}

const server = http.createServer(async (req, res) => {
  if (req.method === 'OPTIONS') {
    res.writeHead(204, CORS_HEADERS);
    res.end();
    return;
  }

  try {
    const url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
    const path = url.pathname.replace(/\/+$/, '') || '/';
    const method = req.method || 'GET';

    if (method === 'GET' && path === '/api/health') {
      return send(res, 200, {
        ok: true,
        servicio: 'punto-de-venta-api',
        demo: demoMode,
        fecha: new Date().toISOString(),
      });
    }

    // -----------------------------------------------------------------------
    // Autenticación
    // -----------------------------------------------------------------------
    if (method === 'POST' && path === '/api/auth/login') {
      limitarLogin(req);
      const body = await readJson(req);
      const usuario = requireString(body.usuario, 'usuario', 30);
      const contrasena = String(body.contrasena || '');
      const row = db.prepare('SELECT * FROM Usuario WHERE Nombre_Usuario = ?').get(usuario);
      if (!row || !verifyPassword(contrasena, row.Contrasena)) {
        throw new HttpError(401, 'Usuario o contraseña incorrectos');
      }
      return send(res, 200, mapUsuario(row));
    }

    if (method === 'POST' && path === '/api/auth/registro') {
      limitarRegistro(req);
      const body = await readJson(req);
      const usuario = requireString(body.usuario, 'usuario', 30);
      const contrasena = requireString(body.contrasena, 'contrasena', 100);
      const nombreCompleto = requireString(
        body.nombreCompleto,
        'nombreCompleto',
        100,
      );
      if (!/^[A-Za-z0-9][A-Za-z0-9._-]{2,29}$/.test(usuario)) {
        throw new HttpError(
          400,
          'El usuario debe tener entre 3 y 30 caracteres: letras, números, punto, guion o guion bajo.',
        );
      }
      if (contrasena.length < 6) {
        throw new HttpError(400, 'La contraseña debe tener al menos 6 caracteres.');
      }
      const totalUsuarios = db
        .prepare('SELECT COUNT(*) AS total FROM Usuario')
        .get().total;
      if (totalUsuarios >= MAX_CUENTAS) {
        throw new HttpError(
          429,
          'La demo alcanzó el límite de cuentas. Usa una cuenta existente.',
        );
      }
      const existente = db
        .prepare('SELECT ID_Usuario FROM Usuario WHERE Nombre_Usuario = ?')
        .get(usuario);
      if (existente) {
        throw new HttpError(409, 'Ese usuario ya existe. Elige otro nombre.');
      }
      const info = db
        .prepare(`
          INSERT INTO Usuario (Nombre_Usuario, Contrasena, Nombre_Completo, Rol)
          VALUES (?, ?, ?, 'USUARIO')
        `)
        .run(usuario, hashPassword(contrasena), nombreCompleto);
      const row = db
        .prepare('SELECT * FROM Usuario WHERE ID_Usuario = ?')
        .get(info.lastInsertRowid);
      return send(res, 201, mapUsuario(row));
    }

    // -----------------------------------------------------------------------
    // Usuarios (solo superusuario)
    // -----------------------------------------------------------------------
    if (method === 'GET' && path === '/api/usuarios') {
      const solicitanteId = requireInt(
        url.searchParams.get('solicitanteId') ?? url.searchParams.get('usuarioId'),
        'solicitanteId',
        1,
      );
      requireSuperusuario(solicitanteId);
      const usuarios = db.prepare('SELECT * FROM Usuario ORDER BY Nombre_Usuario').all();
      return send(res, 200, usuarios.map(mapUsuario));
    }

    if (method === 'POST' && path === '/api/usuarios') {
      const body = await readJson(req);
      const solicitanteId = requireInt(
        body.solicitanteId ?? body.usuarioId,
        'solicitanteId',
        1,
      );
      requireSuperusuario(solicitanteId);

      const usuario = requireString(body.usuario, 'usuario', 30);
      const contrasena = requireString(body.contrasena, 'contrasena', 100);
      const nombreCompleto = requireString(body.nombreCompleto, 'nombreCompleto', 100);
      const rol = normalizar(requireString(body.rol ?? 'USUARIO', 'rol', 30));
      const rolesValidos = ['ADMINISTRADOR', 'SUPERUSUARIO', 'USUARIO'];
      if (!rolesValidos.includes(rol)) {
        throw new HttpError(400, 'Rol inválido. Usa ADMINISTRADOR, SUPERUSUARIO o USUARIO');
      }

      const existente = db
        .prepare('SELECT ID_Usuario FROM Usuario WHERE Nombre_Usuario = ?')
        .get(usuario);
      if (existente) throw new HttpError(409, 'Ya existe un usuario con ese nombre');

      const info = db
        .prepare(`
          INSERT INTO Usuario (Nombre_Usuario, Contrasena, Nombre_Completo, Rol)
          VALUES (?, ?, ?, ?)
        `)
        .run(usuario, hashPassword(contrasena), nombreCompleto, rol);
      const row = db
        .prepare('SELECT * FROM Usuario WHERE ID_Usuario = ?')
        .get(info.lastInsertRowid);
      return send(res, 201, mapUsuario(row));
    }

    // -----------------------------------------------------------------------
    // Productos / inventario
    // -----------------------------------------------------------------------
    if (method === 'GET' && path === '/api/productos') {
      return send(res, 200, listProductos());
    }

    if (method === 'POST' && path === '/api/productos') {
      const body = await readJson(req);
      const nombre = normalizar(requireString(body.nombre, 'nombre', 50));
      const existente = db.prepare('SELECT ID_Producto FROM Producto WHERE Nombre = ?').get(nombre);
      if (existente) throw new HttpError(409, 'Ya existe un producto con ese nombre');

      const proveedor = buscarOCrearProveedor(body.marca);
      const descripcion = String(body.descripcion || '').trim().slice(0, 150);
      const precio = requireNumber(body.precio ?? 0, 'precio');
      const stockMinimo = requireInt(body.stockMinimo ?? 0, 'stockMinimo');
      const stockMaximo = requireInt(body.stockMaximo ?? 50, 'stockMaximo');
      const cantidad = requireInt(body.cantidadInicial ?? 0, 'cantidadInicial');
      if (precio < 0) throw new HttpError(400, 'El precio no puede ser negativo');
      if (stockMaximo < stockMinimo) throw new HttpError(400, 'El stock máximo no puede ser menor al mínimo');
      if (cantidad > stockMaximo) throw new HttpError(400, 'La cantidad inicial supera el stock máximo');

      const info = db
        .prepare(`
          INSERT INTO Producto
            (ID_Proveedor, Nombre, Descripcion, Precio_Venta, Existencia, Stock_Minimo, Stock_Maximo, Activo)
          VALUES (?, ?, ?, ?, ?, ?, ?, 1)
        `)
        .run(proveedor?.ID_Proveedor ?? null, nombre, descripcion, precio, cantidad, stockMinimo, stockMaximo);
      return send(res, 201, getProducto(info.lastInsertRowid));
    }

    let match = path.match(/^\/api\/productos\/(\d+)\/stock-minimo$/);
    if (method === 'PATCH' && match) {
      const id = Number(match[1]);
      const body = await readJson(req);
      const producto = getProducto(id);
      const stockMinimo = requireInt(body.stockMinimo, 'stockMinimo');
      if (stockMinimo > producto.stockMaximo) {
        throw new HttpError(400, 'El stock mínimo no puede superar el stock máximo');
      }
      db.prepare('UPDATE Producto SET Stock_Minimo = ? WHERE ID_Producto = ?').run(stockMinimo, id);
      return send(res, 200, getProducto(id));
    }

    match = path.match(/^\/api\/productos\/(\d+)\/baja$/);
    if (method === 'POST' && match) {
      const id = Number(match[1]);
      const body = await readJson(req);
      const producto = getProducto(id);
      const tipo = normalizar(body.tipo || 'PARCIAL');
      const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
      if (!['PARCIAL', 'TOTAL'].includes(tipo)) {
        throw new HttpError(400, 'El tipo de baja debe ser PARCIAL o TOTAL');
      }
      let cantidad = tipo === 'TOTAL' ? producto.cantidad : requireInt(body.cantidad, 'cantidad', 1);
      if (cantidad > producto.cantidad) {
        throw new HttpError(400, `Solo hay ${producto.cantidad} piezas disponibles`);
      }
      if (cantidad <= 0) throw new HttpError(400, 'No hay piezas por dar de baja');

      transaction(() => {
        db.prepare('UPDATE Producto SET Existencia = Existencia - ? WHERE ID_Producto = ?').run(cantidad, id);
        db.prepare(`
          INSERT INTO Baja_Producto (ID_Producto, ID_Usuario, Fecha_Hora, Cantidad, Tipo_Baja)
          VALUES (?, ?, ?, ?, ?)
        `).run(id, usuarioId, new Date().toISOString(), cantidad, tipo);
      });
      return send(res, 200, getProducto(id));
    }

    match = path.match(/^\/api\/productos\/(\d+)\/baja-temporal$/);
    if (method === 'POST' && match) {
      const id = Number(match[1]);
      const body = await readJson(req);
      const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
      const producto = getProducto(id);
      transaction(() => {
        db.prepare('UPDATE Producto SET Activo = 0 WHERE ID_Producto = ?').run(id);
        db.prepare(`
          INSERT INTO Baja_Producto (ID_Producto, ID_Usuario, Fecha_Hora, Cantidad, Tipo_Baja)
          VALUES (?, ?, ?, ?, 'TEMPORAL')
        `).run(id, usuarioId, new Date().toISOString(), producto.cantidad);
      });
      return send(res, 200, getProducto(id));
    }

    match = path.match(/^\/api\/productos\/(\d+)\/reactivar$/);
    if (method === 'POST' && match) {
      const id = Number(match[1]);
      getProducto(id);
      db.prepare('UPDATE Producto SET Activo = 1 WHERE ID_Producto = ?').run(id);
      return send(res, 200, getProducto(id));
    }

    match = path.match(/^\/api\/productos\/(\d+)$/);
    if (method === 'DELETE' && match) {
      const id = Number(match[1]);
      getProducto(id);
      db.prepare('UPDATE Producto SET Eliminado = 1, Activo = 0 WHERE ID_Producto = ?').run(id);
      return send(res, 200, { ok: true, id });
    }

    // -----------------------------------------------------------------------
    // Proveedores
    // -----------------------------------------------------------------------
    if (method === 'GET' && path === '/api/proveedores') {
      const proveedores = db.prepare('SELECT * FROM Proveedor ORDER BY Nombre').all();
      return send(
        res,
        200,
        proveedores.map((proveedor) => ({
          id: proveedor.ID_Proveedor,
          nombre: proveedor.Nombre,
          productos: listProductos().filter((producto) => producto.proveedorId === proveedor.ID_Proveedor),
        })),
      );
    }

    if (method === 'POST' && path === '/api/proveedores') {
      const body = await readJson(req);
      const nombre = normalizar(requireString(body.nombre, 'nombre', 50));
      const existente = db.prepare('SELECT * FROM Proveedor WHERE Nombre = ?').get(nombre);
      if (existente) {
        return send(res, 200, { id: existente.ID_Proveedor, nombre: existente.Nombre, productos: [] });
      }
      const info = db.prepare('INSERT INTO Proveedor (Nombre) VALUES (?)').run(nombre);
      return send(res, 201, { id: info.lastInsertRowid, nombre, productos: [] });
    }

    match = path.match(/^\/api\/proveedores\/(\d+)$/);
    if (method === 'DELETE' && match) {
      const id = Number(match[1]);
      const proveedor = db.prepare('SELECT * FROM Proveedor WHERE ID_Proveedor = ?').get(id);
      if (!proveedor) throw new HttpError(404, 'Proveedor no encontrado');
      const productos = db
        .prepare('SELECT COUNT(*) AS total FROM Producto WHERE ID_Proveedor = ? AND Eliminado = 0')
        .get(id).total;
      if (productos > 0) {
        throw new HttpError(409, 'No se puede eliminar un proveedor con productos asociados');
      }
      db.prepare('DELETE FROM Proveedor WHERE ID_Proveedor = ?').run(id);
      return send(res, 200, { ok: true, id });
    }

    // -----------------------------------------------------------------------
    // Surtidos (compras a proveedores)
    // -----------------------------------------------------------------------
    if (method === 'GET' && path === '/api/surtidos') {
      const surtidos = db
        .prepare(`
          SELECT s.*, pr.Nombre AS Proveedor_Nombre
          FROM Surtido s
          JOIN Proveedor pr ON pr.ID_Proveedor = s.ID_Proveedor
          ORDER BY s.Fecha_Hora DESC, s.ID_Surtido DESC
        `)
        .all();
      return send(res, 200, surtidos.map(mapSurtido));
    }

    if (method === 'POST' && path === '/api/surtidos') {
      const body = await readJson(req);
      const proveedorId = requireInt(body.proveedorId, 'proveedorId', 1);
      const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
      const metodoPagoId = requireInt(body.metodoPagoId ?? getMetodoId('EFECTIVO'), 'metodoPagoId', 1);
      const lineas = Array.isArray(body.lineas) ? body.lineas : [];
      if (lineas.length === 0) throw new HttpError(400, 'El surtido debe incluir al menos un producto');

      const proveedor = db.prepare('SELECT * FROM Proveedor WHERE ID_Proveedor = ?').get(proveedorId);
      if (!proveedor) throw new HttpError(404, 'Proveedor no encontrado');

      const normalizadas = lineas.map((linea) => {
        const producto = getProducto(requireInt(linea.productoId, 'productoId', 1));
        return {
          productoId: producto.id,
          cantidad: requireInt(linea.cantidad, 'cantidad', 1),
          costoUnitario: requireNumber(linea.costoUnitario ?? 0, 'costoUnitario'),
        };
      });
      const total =
        body.total !== undefined && body.total !== null
          ? requireNumber(body.total, 'total')
          : normalizadas.reduce((suma, linea) => suma + linea.cantidad * linea.costoUnitario, 0);
      if (total < 0) throw new HttpError(400, 'El total no puede ser negativo');

      const id = transaction(() => {
        const info = db
          .prepare(`
            INSERT INTO Surtido (ID_Proveedor, ID_Usuario, ID_Metodo_Pago, Fecha_Hora, Total)
            VALUES (?, ?, ?, ?, ?)
          `)
          .run(proveedorId, usuarioId, metodoPagoId, new Date().toISOString(), total);
        const surtidoId = info.lastInsertRowid;
        const insertDetalle = db.prepare(`
          INSERT INTO Detalle_Surtido (ID_Surtido, ID_Producto, Cantidad, Costo_Unitario)
          VALUES (?, ?, ?, ?)
        `);
        const sumarStock = db.prepare('UPDATE Producto SET Existencia = Existencia + ? WHERE ID_Producto = ?');
        for (const linea of normalizadas) {
          insertDetalle.run(surtidoId, linea.productoId, linea.cantidad, linea.costoUnitario);
          sumarStock.run(linea.cantidad, linea.productoId);
        }
        return surtidoId;
      });

      const row = db
        .prepare(`
          SELECT s.*, pr.Nombre AS Proveedor_Nombre
          FROM Surtido s JOIN Proveedor pr ON pr.ID_Proveedor = s.ID_Proveedor
          WHERE s.ID_Surtido = ?
        `)
        .get(id);
      return send(res, 201, mapSurtido(row));
    }

    match = path.match(/^\/api\/surtidos\/(\d+)$/);
    if (method === 'PUT' && match) {
      const id = Number(match[1]);
      const body = await readJson(req);
      const actual = db.prepare('SELECT * FROM Surtido WHERE ID_Surtido = ?').get(id);
      if (!actual) throw new HttpError(404, 'Surtido no encontrado');

      const proveedorId = requireInt(body.proveedorId ?? actual.ID_Proveedor, 'proveedorId', 1);
      const lineas = Array.isArray(body.lineas) ? body.lineas : [];
      if (lineas.length === 0) throw new HttpError(400, 'El surtido debe incluir al menos un producto');
      const normalizadas = lineas.map((linea) => {
        const producto = getProducto(requireInt(linea.productoId, 'productoId', 1));
        return {
          productoId: producto.id,
          cantidad: requireInt(linea.cantidad, 'cantidad', 1),
          costoUnitario: requireNumber(linea.costoUnitario ?? 0, 'costoUnitario'),
        };
      });
      const total =
        body.total !== undefined && body.total !== null
          ? requireNumber(body.total, 'total')
          : normalizadas.reduce((suma, linea) => suma + linea.cantidad * linea.costoUnitario, 0);

      transaction(() => {
        const anteriores = db
          .prepare('SELECT * FROM Detalle_Surtido WHERE ID_Surtido = ?')
          .all(id);
        const restarStock = db.prepare('UPDATE Producto SET Existencia = Existencia - ? WHERE ID_Producto = ?');
        for (const anterior of anteriores) {
          const producto = db
            .prepare('SELECT Existencia FROM Producto WHERE ID_Producto = ?')
            .get(anterior.ID_Producto);
          if (producto && producto.Existencia < anterior.Cantidad) {
            throw new HttpError(409, 'No hay existencias suficientes para revertir el surtido anterior');
          }
          restarStock.run(anterior.Cantidad, anterior.ID_Producto);
        }
        db.prepare('DELETE FROM Detalle_Surtido WHERE ID_Surtido = ?').run(id);
        const insertDetalle = db.prepare(`
          INSERT INTO Detalle_Surtido (ID_Surtido, ID_Producto, Cantidad, Costo_Unitario)
          VALUES (?, ?, ?, ?)
        `);
        const sumarStock = db.prepare('UPDATE Producto SET Existencia = Existencia + ? WHERE ID_Producto = ?');
        for (const linea of normalizadas) {
          insertDetalle.run(id, linea.productoId, linea.cantidad, linea.costoUnitario);
          sumarStock.run(linea.cantidad, linea.productoId);
        }
        db.prepare('UPDATE Surtido SET ID_Proveedor = ?, Total = ? WHERE ID_Surtido = ?').run(
          proveedorId,
          total,
          id,
        );
      });

      const row = db
        .prepare(`
          SELECT s.*, pr.Nombre AS Proveedor_Nombre
          FROM Surtido s JOIN Proveedor pr ON pr.ID_Proveedor = s.ID_Proveedor
          WHERE s.ID_Surtido = ?
        `)
        .get(id);
      return send(res, 200, mapSurtido(row));
    }

    // -----------------------------------------------------------------------
    // Ventas
    // -----------------------------------------------------------------------
    if (method === 'GET' && path === '/api/ventas') {
      const condiciones = ["COALESCE(v.Concepto, 'VENTA') = 'VENTA'"];
      const parametros = [];

      const fecha = url.searchParams.get('fecha');
      if (fecha) {
        validarFecha(fecha, 'fecha');
        condiciones.push("date(v.Fecha_Hora, 'localtime') = ?");
        parametros.push(fecha);
      } else {
        const hoy = fechaLocal();
        const desde = validarFecha(
          url.searchParams.get('desde') || hoy,
          'desde',
        );
        const hasta = validarFecha(
          url.searchParams.get('hasta') || hoy,
          'hasta',
        );
        condiciones.push("date(v.Fecha_Hora, 'localtime') >= ?");
        parametros.push(desde);
        condiciones.push("date(v.Fecha_Hora, 'localtime') <= ?");
        parametros.push(hasta);
      }

      const texto = normalizar(url.searchParams.get('texto') || '');
      if (texto) {
        const patron = `%${texto}%`;
        condiciones.push(`(
          CAST(v.ID_Venta AS TEXT) LIKE ?
          OR EXISTS (
            SELECT 1 FROM Detalle_Venta dv
            JOIN Producto p ON p.ID_Producto = dv.ID_Producto
            WHERE dv.ID_Venta = v.ID_Venta AND p.Nombre LIKE ?
          )
          OR EXISTS (
            SELECT 1 FROM Usuario u
            WHERE u.ID_Usuario = v.ID_Usuario
              AND (u.Nombre_Completo LIKE ? OR u.Nombre_Usuario LIKE ?)
          )
          OR EXISTS (
            SELECT 1 FROM Metodo_Pago m
            WHERE m.ID_Metodo_Pago = v.ID_Metodo_Pago AND m.Nombre LIKE ?
          )
        )`);
        parametros.push(patron, patron, patron, patron, patron);
      }

      const metodoPagoId = url.searchParams.get('metodoPagoId');
      if (metodoPagoId) {
        condiciones.push('v.ID_Metodo_Pago = ?');
        parametros.push(requireInt(metodoPagoId, 'metodoPagoId', 1));
      } else {
        const medio = normalizar(url.searchParams.get('medio') || '');
        if (medio) {
          condiciones.push(`
            EXISTS (
              SELECT 1 FROM Metodo_Pago m
              WHERE m.ID_Metodo_Pago = v.ID_Metodo_Pago AND m.Nombre = ?
            )
          `);
          parametros.push(medio);
        }
      }

      const estado = normalizar(url.searchParams.get('estado') || 'TODAS');
      if (estado === 'COMPLETADA') {
        condiciones.push(`
          NOT EXISTS (
            SELECT 1 FROM Venta r
            WHERE r.ID_Venta_Origen = v.ID_Venta
              AND r.Concepto IN ('DEVOLUCION', 'CANCELACION')
          )
        `);
      } else if (estado === 'CON_DEVOLUCION') {
        condiciones.push(`
          EXISTS (
            SELECT 1 FROM Venta r
            WHERE r.ID_Venta_Origen = v.ID_Venta
              AND r.Concepto IN ('DEVOLUCION', 'CANCELACION')
          )
        `);
      } else if (estado === 'CANCELADA') {
        condiciones.push(`
          EXISTS (
            SELECT 1 FROM Venta r
            WHERE r.ID_Venta_Origen = v.ID_Venta
              AND r.Concepto = 'CANCELACION'
          )
        `);
      } else if (estado !== 'TODAS' && estado !== '') {
        throw new HttpError(
          400,
          'Estado inválido. Usa TODAS, COMPLETADA, CON_DEVOLUCION o CANCELADA',
        );
      }

      const limite = leerLimite(url);
      const ventas = db
        .prepare(`
          SELECT v.*, m.Nombre AS Metodo_Nombre
          FROM Venta v
          LEFT JOIN Metodo_Pago m ON m.ID_Metodo_Pago = v.ID_Metodo_Pago
          WHERE ${condiciones.join(' AND ')}
          ORDER BY v.Fecha_Hora DESC, v.ID_Venta DESC
          LIMIT ?
        `)
        .all(...parametros, limite);
      return send(res, 200, ventas.map(mapVenta));
    }

    const ventaMatch = path.match(/^\/api\/ventas\/(\d+)$/);
    if (method === 'GET' && ventaMatch) {
      const row = getVentaRow(Number(ventaMatch[1]));
      if (!row) throw new HttpError(404, 'Venta no encontrada');
      return send(res, 200, mapVenta(row));
    }

    const devolucionMatch = path.match(/^\/api\/ventas\/(\d+)\/devolucion$/);
    if (method === 'POST' && devolucionMatch) {
      const ventaId = Number(devolucionMatch[1]);
      const body = await readJson(req);
      const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
      const motivo = requireString(body.motivo, 'motivo', 200);
      const solicitadas = new Map();
      const lineasBody = Array.isArray(body.lineas) ? body.lineas : [];
      if (lineasBody.length === 0) {
        throw new HttpError(400, 'Indica al menos un producto para devolver');
      }
      for (const linea of lineasBody) {
        const productoId = requireInt(linea.productoId, 'productoId', 1);
        const cantidad = requireInt(linea.cantidad, 'cantidad', 1);
        solicitadas.set(productoId, (solicitadas.get(productoId) || 0) + cantidad);
      }

      const ventaOriginal = getVentaRow(ventaId);
      if (!ventaOriginal) throw new HttpError(404, 'Venta no encontrada');
      if ((ventaOriginal.Concepto || 'VENTA') !== 'VENTA') {
        throw new HttpError(400, 'Solo se pueden devolver ventas');
      }
      const movimientos = movimientosDeVenta(ventaId);
      if (movimientos.some((movimiento) => movimiento.Concepto === 'CANCELACION')) {
        throw new HttpError(409, 'La venta está cancelada y ya no admite devoluciones');
      }

      const originales = new Map(
        lineasOriginales(ventaId).map((linea) => [linea.productoId, linea]),
      );
      const devueltos = devueltosPorProducto(ventaId);
      const lineas = [];
      for (const [productoId, cantidad] of solicitadas) {
        const original = originales.get(productoId);
        if (!original) {
          throw new HttpError(400, 'Uno de los productos no pertenece a la venta');
        }
        const disponible = original.cantidad - Number(devueltos[productoId] || 0);
        if (cantidad > disponible) {
          throw new HttpError(
            409,
            `Solo se pueden devolver ${disponible} pieza(s) de ${original.producto}`,
          );
        }
        lineas.push({
          productoId,
          cantidad,
          precioUnitario: original.precioUnitario,
        });
      }

      const movimientoId = transaction(() =>
        registrarMovimientoVenta({
          ventaOriginal,
          concepto: 'DEVOLUCION',
          motivo,
          usuarioId,
          lineas,
        }),
      );
      return send(res, 201, {
        venta: mapVenta(getVentaRow(ventaId)),
        movimiento: mapVenta(getVentaRow(movimientoId)),
      });
    }

    const cancelacionMatch = path.match(/^\/api\/ventas\/(\d+)\/cancelar$/);
    if (method === 'POST' && cancelacionMatch) {
      const ventaId = Number(cancelacionMatch[1]);
      const body = await readJson(req);
      const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
      const motivo = requireString(body.motivo, 'motivo', 200);

      const ventaOriginal = getVentaRow(ventaId);
      if (!ventaOriginal) throw new HttpError(404, 'Venta no encontrada');
      if ((ventaOriginal.Concepto || 'VENTA') !== 'VENTA') {
        throw new HttpError(400, 'Solo se pueden cancelar ventas');
      }
      const movimientos = movimientosDeVenta(ventaId);
      if (movimientos.some((movimiento) => movimiento.Concepto === 'CANCELACION')) {
        throw new HttpError(409, 'La venta ya está cancelada');
      }

      const devueltos = devueltosPorProducto(ventaId);
      const lineas = lineasOriginales(ventaId)
        .map((linea) => ({
          ...linea,
          cantidad: linea.cantidad - Number(devueltos[linea.productoId] || 0),
        }))
        .filter((linea) => linea.cantidad > 0);
      if (lineas.length === 0) {
        throw new HttpError(409, 'La venta ya fue devuelta por completo');
      }

      const movimientoId = transaction(() =>
        registrarMovimientoVenta({
          ventaOriginal,
          concepto: 'CANCELACION',
          motivo,
          usuarioId,
          lineas,
        }),
      );
      return send(res, 201, {
        venta: mapVenta(getVentaRow(ventaId)),
        movimiento: mapVenta(getVentaRow(movimientoId)),
      });
    }

    if (method === 'POST' && path === '/api/ventas') {
      const body = await readJson(req);
      const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
      const metodoPagoId = requireInt(body.metodoPagoId ?? getMetodoId(body.medioPago), 'metodoPagoId', 1);
      const lineas = Array.isArray(body.lineas) ? body.lineas : [];
      if (lineas.length === 0) throw new HttpError(400, 'La venta debe incluir al menos un producto');

      const normalizadas = lineas.map((linea) => {
        const producto = getProducto(requireInt(linea.productoId, 'productoId', 1));
        const cantidad = requireInt(linea.cantidad, 'cantidad', 1);
        if (!producto.activo) throw new HttpError(409, `${producto.nombre} no está disponible`);
        if (cantidad > producto.cantidad) {
          throw new HttpError(409, `Solo hay ${producto.cantidad} piezas de ${producto.nombre}`);
        }
        return {
          productoId: producto.id,
          cantidad,
          precioUnitario: requireNumber(linea.precioUnitario ?? producto.precio, 'precioUnitario'),
        };
      });
      const total = normalizadas.reduce(
        (suma, linea) => suma + linea.cantidad * linea.precioUnitario,
        0,
      );

      const id = transaction(() => {
        const corte = getOrCreateOpenCorte(usuarioId);
        const info = db
          .prepare(`
            INSERT INTO Venta (Fecha_Hora, Total, ID_Metodo_Pago, ID_Usuario, ID_Corte)
            VALUES (?, ?, ?, ?, ?)
          `)
          .run(new Date().toISOString(), total, metodoPagoId, usuarioId, corte.ID_Corte);
        const ventaId = info.lastInsertRowid;
        const insertDetalle = db.prepare(`
          INSERT INTO Detalle_Venta (ID_Venta, ID_Producto, Cantidad, Precio_Unitario)
          VALUES (?, ?, ?, ?)
        `);
        const restarStock = db.prepare('UPDATE Producto SET Existencia = Existencia - ? WHERE ID_Producto = ?');
        for (const linea of normalizadas) {
          insertDetalle.run(ventaId, linea.productoId, linea.cantidad, linea.precioUnitario);
          restarStock.run(linea.cantidad, linea.productoId);
        }
        return ventaId;
      });

      const row = db.prepare('SELECT * FROM Venta WHERE ID_Venta = ?').get(id);
      return send(res, 201, mapVenta(row));
    }

    // -----------------------------------------------------------------------
    // Caja
    // -----------------------------------------------------------------------
    if (method === 'GET' && path === '/api/caja/actual') {
      const usuarioId = Number(url.searchParams.get('usuarioId') || 1);
      return send(res, 200, getCaja(usuarioId));
    }

    if (method === 'PATCH' && path === '/api/caja/fondo') {
      const body = await readJson(req);
      const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
      const fondo = requireNumber(body.fondoInicial, 'fondoInicial');
      if (fondo < 0) throw new HttpError(400, 'El fondo no puede ser negativo');
      const corte = getOrCreateOpenCorte(usuarioId);
      db.prepare('UPDATE Corte_Caja SET Fondo_Inicial = ? WHERE ID_Corte = ?').run(fondo, corte.ID_Corte);
      return send(res, 200, getCaja(usuarioId));
    }

    if (method === 'POST' && path === '/api/caja/pagos') {
      const body = await readJson(req);
      const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
      const metodoPagoId = requireInt(body.metodoPagoId ?? getMetodoId(body.medioPago), 'metodoPagoId', 1);
      const total = requireNumber(body.total, 'total');
      if (total <= 0) throw new HttpError(400, 'El total debe ser mayor a cero');
      const corte = getOrCreateOpenCorte(usuarioId);
      const info = db
        .prepare(`
          INSERT INTO Venta (Fecha_Hora, Total, ID_Metodo_Pago, ID_Usuario, ID_Corte, Concepto)
          VALUES (?, ?, ?, ?, ?, 'PAGO')
        `)
        .run(new Date().toISOString(), total, metodoPagoId, usuarioId, corte.ID_Corte);
      const row = db.prepare('SELECT * FROM Venta WHERE ID_Venta = ?').get(info.lastInsertRowid);
      return send(res, 201, mapVenta(row));
    }

    if (method === 'POST' && path === '/api/caja/cerrar') {
      const body = await readJson(req);
      const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
      const corte = getOpenCorte();
      if (!corte) throw new HttpError(404, 'No hay un corte de caja abierto');
      const { totalVentas, totales } = computeCorteTotales(corte.ID_Corte);
      const totalSurtidos = Number(
        db
          .prepare('SELECT COALESCE(SUM(Total), 0) AS total FROM Surtido WHERE Fecha_Hora >= ?')
          .get(corte.Fecha_Hora_Apertura).total || 0,
      );
      const efectivoEsperado = Number(corte.Fondo_Inicial || 0) + Number(totales.EFECTIVO || 0);
      const efectivoContado =
        body.efectivoContado === undefined || body.efectivoContado === null
          ? efectivoEsperado
          : requireNumber(body.efectivoContado, 'efectivoContado');
      const ahora = new Date().toISOString();
      db.prepare(`
        UPDATE Corte_Caja
        SET Estado = 'CERRADO',
            Fecha_Hora_Cierre = ?,
            Total_Ventas = ?,
            Total_Surtidos = ?,
            Saldo = ?,
            Efectivo_Contado = ?
        WHERE ID_Corte = ?
      `).run(
        ahora,
        totalVentas,
        totalSurtidos,
        totalVentas - totalSurtidos,
        efectivoContado,
        corte.ID_Corte,
      );
      // Abre el siguiente turno conservando el fondo inicial del anterior.
      db.prepare(`
        INSERT INTO Corte_Caja
          (ID_Usuario, Fecha, Fecha_Hora_Apertura, Fondo_Inicial, Estado)
        VALUES (?, ?, ?, ?, 'ABIERTO')
      `).run(usuarioId, fechaLocal(), ahora, Number(corte.Fondo_Inicial || 0));
      const actualizado = db.prepare('SELECT * FROM Corte_Caja WHERE ID_Corte = ?').get(corte.ID_Corte);
      return send(res, 200, { ...mapCorte(actualizado), usuarioId });
    }

    // -----------------------------------------------------------------------
    // Historial de cortes
    // -----------------------------------------------------------------------
    if (method === 'GET' && path === '/api/cortes') {
      const solicitado = Number(url.searchParams.get('limite') || 60);
      const limite = Number.isFinite(solicitado)
        ? Math.min(Math.max(Math.trunc(solicitado), 1), 100)
        : 60;
      return send(res, 200, listarCortes(limite));
    }

    const corteMatch = path.match(/^\/api\/cortes\/(\d+)$/);
    if (method === 'GET' && corteMatch) {
      return send(res, 200, detalleCorte(Number(corteMatch[1])));
    }

    // -----------------------------------------------------------------------
    // Reportes
    // -----------------------------------------------------------------------
    if (method === 'GET' && path === '/api/reportes') {
      const meses = {
        ENERO: '01', FEBRERO: '02', MARZO: '03', ABRIL: '04', MAYO: '05', JUNIO: '06',
        JULIO: '07', AGOSTO: '08', SEPTIEMBRE: '09', OCTUBRE: '10', NOVIEMBRE: '11', DICIEMBRE: '12',
      };
      const periodo = normalizar(url.searchParams.get('periodo') || '');
      const mes = meses[periodo];
      if (!mes) throw new HttpError(400, 'Periodo inválido');
      const anio = String(url.searchParams.get('anio') || new Date().getFullYear());
      const ventas = db
        .prepare(`
          SELECT * FROM Venta
          WHERE strftime('%m', Fecha_Hora, 'localtime') = ?
            AND strftime('%Y', Fecha_Hora, 'localtime') = ?
        `)
        .all(mes, anio);
      const totalVentas = ventas.reduce((suma, venta) => suma + Number(venta.Total || 0), 0);
      const surtidos = db
        .prepare(`
          SELECT * FROM Surtido
          WHERE strftime('%m', Fecha_Hora, 'localtime') = ?
            AND strftime('%Y', Fecha_Hora, 'localtime') = ?
        `)
        .all(mes, anio);
      const totalSurtidos = surtidos.reduce((suma, surtido) => suma + Number(surtido.Total || 0), 0);
      const topProductos = db
        .prepare(`
          SELECT p.Nombre AS nombre, SUM(dv.Cantidad) AS piezas, SUM(dv.Cantidad * dv.Precio_Unitario) AS importe
          FROM Detalle_Venta dv
          JOIN Venta v ON v.ID_Venta = dv.ID_Venta
          JOIN Producto p ON p.ID_Producto = dv.ID_Producto
          WHERE strftime('%m', v.Fecha_Hora, 'localtime') = ?
            AND strftime('%Y', v.Fecha_Hora, 'localtime') = ?
          GROUP BY p.ID_Producto
          ORDER BY piezas DESC
          LIMIT 5
        `)
        .all(mes, anio);
      return send(res, 200, {
        periodo,
        anio,
        numVentas: ventas.length,
        totalVentas,
        totalSurtidos,
        saldo: totalVentas - totalSurtidos,
        topProductos,
      });
    }

    throw new HttpError(404, `Ruta no encontrada: ${method} ${path}`);
  } catch (error) {
    sendError(res, error);
  }
});

// 0.0.0.0 para que dispositivos móviles en la misma red puedan conectar.
server.listen(PORT, '0.0.0.0', () => {
  console.log(`API del punto de venta escuchando en http://localhost:${PORT}/api`);
  if (demoMode) {
    console.log('Modo demostración activo: usuarios demo y demo.caja (contraseña en DEMO_PASSWORD).');
  } else {
    console.log('Usuarios de prueba: admin/admin, super/super, user/user');
  }
});
