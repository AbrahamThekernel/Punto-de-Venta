// API del punto de venta para Cloudflare Workers + D1 (demo pública).
//
// Es el mismo contrato que server/src/index.js, pero con consultas asíncronas
// (D1) y contraseñas con PBKDF2 (Web Crypto). Pensado para la demo pública:
// DEMO_MODE=true crea las cuentas demo y demo.caja y bloquea la administración
// de usuarios.

const MAX_BODY_BYTES = 1_000_000;
const LOGIN_WINDOW_MS = 60_000;
const LOGIN_MAX_INTENTOS = 20;
const REGISTRO_MAX_INTENTOS = 10;
const MAX_CUENTAS = 300;
const PBKDF2_ITERACIONES = 2_000;
const OFFSET_HORAS = -6; // America/Mexico_City (sin horario de verano)
const OFFSET_SQL = `${OFFSET_HORAS} hours`;

/** Esquema completo. Se ejecuta con CREATE IF NOT EXISTS al primer uso. */
const ESQUEMA = `
CREATE TABLE IF NOT EXISTS Usuario (
  ID_Usuario INTEGER PRIMARY KEY AUTOINCREMENT,
  Nombre_Usuario TEXT NOT NULL UNIQUE,
  Contrasena TEXT NOT NULL,
  Nombre_Completo TEXT NOT NULL,
  Rol TEXT NOT NULL DEFAULT 'USUARIO'
);

CREATE TABLE IF NOT EXISTS Metodo_Pago (
  ID_Metodo_Pago INTEGER PRIMARY KEY AUTOINCREMENT,
  Nombre TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS Proveedor (
  ID_Proveedor INTEGER PRIMARY KEY AUTOINCREMENT,
  Nombre TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS Producto (
  ID_Producto INTEGER PRIMARY KEY AUTOINCREMENT,
  ID_Proveedor INTEGER,
  Nombre TEXT NOT NULL UNIQUE,
  Descripcion TEXT NOT NULL DEFAULT '',
  Precio_Venta REAL NOT NULL DEFAULT 0,
  Existencia INTEGER NOT NULL DEFAULT 0,
  Stock_Minimo INTEGER NOT NULL DEFAULT 0,
  Stock_Maximo INTEGER NOT NULL DEFAULT 50,
  Activo INTEGER NOT NULL DEFAULT 1,
  Eliminado INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (ID_Proveedor) REFERENCES Proveedor(ID_Proveedor)
);

CREATE TABLE IF NOT EXISTS Corte_Caja (
  ID_Corte INTEGER PRIMARY KEY AUTOINCREMENT,
  ID_Usuario INTEGER NOT NULL,
  Fecha TEXT NOT NULL,
  Fecha_Hora_Apertura TEXT NOT NULL,
  Fecha_Hora_Cierre TEXT,
  Fondo_Inicial REAL NOT NULL DEFAULT 0,
  Total_Ventas REAL NOT NULL DEFAULT 0,
  Total_Surtidos REAL NOT NULL DEFAULT 0,
  Saldo REAL NOT NULL DEFAULT 0,
  Efectivo_Contado REAL,
  Estado TEXT NOT NULL DEFAULT 'ABIERTO',
  FOREIGN KEY (ID_Usuario) REFERENCES Usuario(ID_Usuario)
);

CREATE TABLE IF NOT EXISTS Venta (
  ID_Venta INTEGER PRIMARY KEY AUTOINCREMENT,
  Fecha_Hora TEXT NOT NULL,
  Total REAL NOT NULL,
  ID_Metodo_Pago INTEGER NOT NULL,
  ID_Usuario INTEGER NOT NULL,
  ID_Corte INTEGER,
  Concepto TEXT NOT NULL DEFAULT 'VENTA',
  ID_Venta_Origen INTEGER,
  Motivo TEXT,
  FOREIGN KEY (ID_Metodo_Pago) REFERENCES Metodo_Pago(ID_Metodo_Pago),
  FOREIGN KEY (ID_Usuario) REFERENCES Usuario(ID_Usuario),
  FOREIGN KEY (ID_Corte) REFERENCES Corte_Caja(ID_Corte),
  FOREIGN KEY (ID_Venta_Origen) REFERENCES Venta(ID_Venta)
);

CREATE TABLE IF NOT EXISTS Detalle_Venta (
  ID_Venta INTEGER NOT NULL,
  ID_Producto INTEGER NOT NULL,
  Cantidad INTEGER NOT NULL,
  Precio_Unitario REAL NOT NULL,
  PRIMARY KEY (ID_Venta, ID_Producto),
  FOREIGN KEY (ID_Venta) REFERENCES Venta(ID_Venta) ON DELETE CASCADE,
  FOREIGN KEY (ID_Producto) REFERENCES Producto(ID_Producto)
);

CREATE TABLE IF NOT EXISTS Surtido (
  ID_Surtido INTEGER PRIMARY KEY AUTOINCREMENT,
  ID_Proveedor INTEGER NOT NULL,
  ID_Usuario INTEGER NOT NULL,
  ID_Metodo_Pago INTEGER NOT NULL,
  Fecha_Hora TEXT NOT NULL,
  Total REAL NOT NULL,
  FOREIGN KEY (ID_Proveedor) REFERENCES Proveedor(ID_Proveedor),
  FOREIGN KEY (ID_Usuario) REFERENCES Usuario(ID_Usuario),
  FOREIGN KEY (ID_Metodo_Pago) REFERENCES Metodo_Pago(ID_Metodo_Pago)
);

CREATE TABLE IF NOT EXISTS Detalle_Surtido (
  ID_Surtido INTEGER NOT NULL,
  ID_Producto INTEGER NOT NULL,
  Cantidad INTEGER NOT NULL,
  Costo_Unitario REAL NOT NULL,
  PRIMARY KEY (ID_Surtido, ID_Producto),
  FOREIGN KEY (ID_Surtido) REFERENCES Surtido(ID_Surtido) ON DELETE CASCADE,
  FOREIGN KEY (ID_Producto) REFERENCES Producto(ID_Producto)
);

CREATE TABLE IF NOT EXISTS Baja_Producto (
  ID_Baja INTEGER PRIMARY KEY AUTOINCREMENT,
  ID_Producto INTEGER NOT NULL,
  ID_Usuario INTEGER NOT NULL,
  Fecha_Hora TEXT NOT NULL,
  Cantidad INTEGER NOT NULL,
  Tipo_Baja TEXT NOT NULL,
  FOREIGN KEY (ID_Producto) REFERENCES Producto(ID_Producto),
  FOREIGN KEY (ID_Usuario) REFERENCES Usuario(ID_Usuario)
);

CREATE TABLE IF NOT EXISTS Login_Intento (
  IP TEXT PRIMARY KEY,
  Inicio INTEGER NOT NULL,
  Total INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_venta_fecha ON Venta(Fecha_Hora);
CREATE INDEX IF NOT EXISTS idx_venta_corte ON Venta(ID_Corte);
CREATE INDEX IF NOT EXISTS idx_surtido_fecha ON Surtido(Fecha_Hora);
CREATE INDEX IF NOT EXISTS idx_baja_producto ON Baja_Producto(ID_Producto);
`;

const METODOS = ['EFECTIVO', 'TARJETA', 'CARTERA DIGITAL', 'TRANSFERENCIA'];

const PROVEEDORES_SEMILLA = [
  'MARLBORO',
  'BONAFONT',
  'COCA COLA',
  'GALLO',
  'SKWINKLES',
  'BIMBO',
];

const PRODUCTOS_SEMILLA = [
  {
    nombre: 'CIGARROS MARLBORO CLAVO',
    proveedor: 'MARLBORO',
    cantidad: 5,
    stockMinimo: 5,
    stockMaximo: 40,
    descripcion: 'Cajetilla de cigarros sabor clavo.',
    precio: 75,
  },
  {
    nombre: 'AGUA PURIFICADA 1L',
    proveedor: 'BONAFONT',
    cantidad: 24,
    stockMinimo: 10,
    stockMaximo: 48,
    descripcion: 'Botella de agua purificada de 1 litro.',
    precio: 15,
  },
  {
    nombre: 'REFRESCO COCA COLA 600ML',
    proveedor: 'COCA COLA',
    cantidad: 18,
    stockMinimo: 8,
    stockMaximo: 36,
    descripcion: 'Refresco de cola de 600 ml.',
    precio: 20,
  },
  {
    nombre: 'GALLO FRIJOLES',
    proveedor: 'GALLO',
    cantidad: 12,
    stockMinimo: 6,
    stockMaximo: 24,
    descripcion: 'Frijoles refritos en bolsa.',
    precio: 25,
  },
  {
    nombre: 'GOMITAS SKWINKLES',
    proveedor: 'SKWINKLES',
    cantidad: 30,
    stockMinimo: 10,
    stockMaximo: 60,
    descripcion: 'Gomitas sabor sandía.',
    precio: 18,
  },
  {
    nombre: 'PAN BLANCO GRANDE',
    proveedor: 'BIMBO',
    cantidad: 8,
    stockMinimo: 5,
    stockMaximo: 30,
    descripcion: 'Pan blanco de caja grande.',
    precio: 45,
  },
];

const USUARIOS_SIMULADOS = [
  {
    usuario: 'simulado.caja',
    contrasena: 'simulado123',
    nombreCompleto: 'Cajera Simulada (datos de ejemplo)',
    rol: 'USUARIO',
  },
  {
    usuario: 'simulado.admin',
    contrasena: 'simulado123',
    nombreCompleto: 'Administradora Simulada (datos de ejemplo)',
    rol: 'ADMINISTRADOR',
  },
  {
    usuario: 'simulado.super',
    contrasena: 'simulado123',
    nombreCompleto: 'Superusuario Simulado (datos de ejemplo)',
    rol: 'SUPERUSUARIO',
  },
];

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

function json(status, data) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
      'X-Content-Type-Options': 'nosniff',
      ...CORS_HEADERS,
    },
  });
}

function esDemo(env) {
  const valor = String(env.DEMO_MODE ?? 'true').toLowerCase();
  return !['0', 'false', 'no'].includes(valor);
}

// ---------------------------------------------------------------------------
// Utilidades de texto y fechas
// ---------------------------------------------------------------------------

function normalizar(texto) {
  return String(texto || '')
    .trim()
    .replace(/\s+/g, ' ')
    .toUpperCase();
}

function fechaLocal(date = new Date()) {
  const d = new Date(date.getTime() + OFFSET_HORAS * 3600 * 1000);
  const mes = String(d.getUTCMonth() + 1).padStart(2, '0');
  const dia = String(d.getUTCDate()).padStart(2, '0');
  return `${d.getUTCFullYear()}-${mes}-${dia}`;
}

function formatFecha(iso) {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return String(iso || '');
  const d = new Date(date.getTime() + OFFSET_HORAS * 3600 * 1000);
  const pad = (n) => String(n).padStart(2, '0');
  return `${pad(d.getUTCDate())}/${pad(d.getUTCMonth() + 1)}/${d.getUTCFullYear()} - ${pad(
    d.getUTCHours(),
  )}:${pad(d.getUTCMinutes())} HRS`;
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

async function readJson(request) {
  const raw = await request.text();
  if (raw.length > MAX_BODY_BYTES) {
    throw new HttpError(413, 'La petición es demasiado grande');
  }
  if (!raw.trim()) return {};
  try {
    return JSON.parse(raw);
  } catch {
    throw new HttpError(400, 'El cuerpo de la petición no es JSON válido');
  }
}

// ---------------------------------------------------------------------------
// Consultas D1
// ---------------------------------------------------------------------------

async function uno(env, sql, ...params) {
  return env.DB.prepare(sql)
    .bind(...params)
    .first();
}

async function varios(env, sql, ...params) {
  const resultado = await env.DB.prepare(sql)
    .bind(...params)
    .all();
  return resultado.results || [];
}

async function ejecutar(env, sql, ...params) {
  return env.DB.prepare(sql)
    .bind(...params)
    .run();
}

// ---------------------------------------------------------------------------
// Contraseñas (PBKDF2-SHA256, Web Crypto)
// ---------------------------------------------------------------------------

const encoder = new TextEncoder();

function aBase64(bytes) {
  let binario = '';
  for (const byte of bytes) binario += String.fromCharCode(byte);
  return btoa(binario);
}

function deBase64(texto) {
  return Uint8Array.from(atob(texto), (c) => c.charCodeAt(0));
}

async function derivar(password, salt, iteraciones) {
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(password),
    'PBKDF2',
    false,
    ['deriveBits'],
  );
  const bits = await crypto.subtle.deriveBits(
    { name: 'PBKDF2', salt, iterations: iteraciones, hash: 'SHA-256' },
    key,
    256,
  );
  return new Uint8Array(bits);
}

async function hashPassword(password) {
  const salt = crypto.getRandomValues(new Uint8Array(16));
  const hash = await derivar(password, salt, PBKDF2_ITERACIONES);
  return `pbkdf2$${PBKDF2_ITERACIONES}$${aBase64(salt)}$${aBase64(hash)}`;
}

async function verifyPassword(password, stored) {
  const partes = String(stored || '').split('$');
  if (partes.length !== 4 || partes[0] !== 'pbkdf2') return false;
  const iteraciones = Number(partes[1]);
  if (!Number.isInteger(iteraciones) || iteraciones < 1) return false;
  const salt = deBase64(partes[2]);
  const esperado = deBase64(partes[3]);
  const calculado = await derivar(password, salt, iteraciones);
  if (calculado.length !== esperado.length) return false;
  let diferencia = 0;
  for (let i = 0; i < calculado.length; i += 1) {
    diferencia |= calculado[i] ^ esperado[i];
  }
  return diferencia === 0;
}

// ---------------------------------------------------------------------------
// Inicialización y datos de ejemplo
// ---------------------------------------------------------------------------

let listo = null;

function ensureReady(env) {
  if (!listo) {
    listo = inicializar(env).catch((error) => {
      listo = null;
      throw error;
    });
  }
  return listo;
}

async function upsertUsuario(env, usuario, contrasena, nombreCompleto, rol) {
  await ejecutar(
    env,
    `INSERT INTO Usuario (Nombre_Usuario, Contrasena, Nombre_Completo, Rol)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(Nombre_Usuario) DO UPDATE SET Contrasena = excluded.Contrasena`,
    usuario,
    contrasena,
    nombreCompleto,
    rol,
  );
}

async function inicializar(env) {
  // D1.exec() parte el texto por saltos de línea, así que enviamos cada
  // sentencia por separado (todas caben sin punto y coma dentro de literales).
  const sentenciasEsquema = ESQUEMA.split(';')
    .map((sentencia) => sentencia.trim())
    .filter(Boolean)
    .map((sentencia) => env.DB.prepare(sentencia));
  await env.DB.batch(sentenciasEsquema);

  // Migración para bases creadas antes de las devoluciones y cancelaciones.
  let columnasVenta = [];
  try {
    columnasVenta = await varios(env, 'PRAGMA table_info(Venta)');
  } catch {
    const muestra = await uno(env, 'SELECT * FROM Venta LIMIT 1');
    columnasVenta = muestra
      ? Object.keys(muestra).map((name) => ({ name }))
      : [];
  }
  const nombresColumnas = columnasVenta.map((columna) => columna.name);
  if (!nombresColumnas.includes('ID_Venta_Origen')) {
    await ejecutar(env, 'ALTER TABLE Venta ADD COLUMN ID_Venta_Origen INTEGER');
  }
  if (!nombresColumnas.includes('Motivo')) {
    await ejecutar(env, 'ALTER TABLE Venta ADD COLUMN Motivo TEXT');
  }
  await ejecutar(
    env,
    'CREATE INDEX IF NOT EXISTS idx_venta_origen ON Venta(ID_Venta_Origen)',
  );

  const demo = esDemo(env);
  const demoPassword = env.DEMO_PASSWORD || 'demo123';
  const { total } = await uno(env, 'SELECT COUNT(*) AS total FROM Usuario');

  if (total === 0) {
    if (demo) {
      await upsertUsuario(
        env,
        'demo',
        await hashPassword(demoPassword),
        'Cuenta de demostración',
        'ADMINISTRADOR',
      );
      await upsertUsuario(
        env,
        'demo.caja',
        await hashPassword(demoPassword),
        'Caja de demostración',
        'USUARIO',
      );
    } else {
      await upsertUsuario(env, 'admin', await hashPassword('admin'), 'Administrador del sistema', 'ADMINISTRADOR');
      await upsertUsuario(env, 'super', await hashPassword('super'), 'Superusuario del sistema', 'SUPERUSUARIO');
      await upsertUsuario(env, 'user', await hashPassword('user'), 'Usuario de mostrador', 'USUARIO');
    }
  }

  if (!demo) {
    for (const u of USUARIOS_SIMULADOS) {
      await ejecutar(
        env,
        'INSERT OR IGNORE INTO Usuario (Nombre_Usuario, Contrasena, Nombre_Completo, Rol) VALUES (?, ?, ?, ?)',
        u.usuario,
        await hashPassword(u.contrasena),
        u.nombreCompleto,
        u.rol,
      );
    }
  } else if (total > 0) {
    // Volumen creado antes en modo normal: invalida las cuentas conocidas.
    await ejecutar(
      env,
      `UPDATE Usuario SET Contrasena = ?
       WHERE Nombre_Usuario IN ('admin', 'super', 'user', 'simulado.caja', 'simulado.admin', 'simulado.super')`,
      await hashPassword(crypto.randomUUID()),
    );
    await upsertUsuario(
      env,
      'demo',
      await hashPassword(demoPassword),
      'Cuenta de demostración',
      'ADMINISTRADOR',
    );
    await upsertUsuario(
      env,
      'demo.caja',
      await hashPassword(demoPassword),
      'Caja de demostración',
      'USUARIO',
    );
  }

  const metodos = await uno(env, 'SELECT COUNT(*) AS total FROM Metodo_Pago');
  if (metodos.total === 0) {
    await env.DB.batch(METODOS.map((nombre) => env.DB.prepare('INSERT OR IGNORE INTO Metodo_Pago (Nombre) VALUES (?)').bind(nombre)));
  }

  const proveedores = await uno(env, 'SELECT COUNT(*) AS total FROM Proveedor');
  if (proveedores.total === 0) {
    await env.DB.batch(
      PROVEEDORES_SEMILLA.map((nombre) =>
        env.DB.prepare('INSERT OR IGNORE INTO Proveedor (Nombre) VALUES (?)').bind(nombre),
      ),
    );
  }

  const productos = await uno(env, 'SELECT COUNT(*) AS total FROM Producto');
  if (productos.total === 0) {
    const filas = await varios(env, 'SELECT ID_Proveedor, Nombre FROM Proveedor');
    const porNombre = new Map(filas.map((fila) => [fila.Nombre, fila.ID_Proveedor]));
    await env.DB.batch(
      PRODUCTOS_SEMILLA.map((producto) =>
        env.DB.prepare(
          `INSERT OR IGNORE INTO Producto
             (ID_Proveedor, Nombre, Descripcion, Precio_Venta, Existencia, Stock_Minimo, Stock_Maximo, Activo)
           VALUES (?, ?, ?, ?, ?, ?, ?, 1)`,
        ).bind(
          porNombre.get(producto.proveedor) ?? null,
          producto.nombre,
          producto.descripcion,
          producto.precio,
          producto.cantidad,
          producto.stockMinimo,
          producto.stockMaximo,
        ),
      ),
    );
  }

  await sembrarCortesDemo(env);
}

/// Crea dos cortes cerrados de ejemplo para que la demo pública muestre el
/// historial con ventas, productos y descarga de PDF desde el primer uso.
async function sembrarCortesDemo(env) {
  if (!esDemo(env)) return;

  const cerrados = await uno(
    env,
    "SELECT COUNT(*) AS total FROM Corte_Caja WHERE Estado = 'CERRADO'",
  );
  if (Number(cerrados?.total || 0) > 0) return;
  const ventasExistentes = await uno(env, 'SELECT COUNT(*) AS total FROM Venta');
  if (Number(ventasExistentes?.total || 0) > 0) return;

  const cajero = await uno(
    env,
    "SELECT ID_Usuario FROM Usuario WHERE Nombre_Usuario = 'demo.caja'",
  );
  const efectivo = await uno(
    env,
    "SELECT ID_Metodo_Pago FROM Metodo_Pago WHERE Nombre = 'EFECTIVO'",
  );
  const tarjeta = await uno(
    env,
    "SELECT ID_Metodo_Pago FROM Metodo_Pago WHERE Nombre = 'TARJETA'",
  );
  const productos = await varios(
    env,
    'SELECT ID_Producto, Precio_Venta FROM Producto WHERE Activo = 1 ORDER BY ID_Producto LIMIT 3',
  );
  if (!cajero || !efectivo || productos.length < 2) return;

  const idEfectivo = efectivo.ID_Metodo_Pago;
  const idTarjeta = tarjeta?.ID_Metodo_Pago ?? idEfectivo;
  const planes = [
    {
      diasAtras: 1,
      ventas: [
        { hora: 15, medio: idEfectivo, lineas: [[0, 2], [1, 1]] },
        { hora: 18, medio: idTarjeta, lineas: [[2, 1]] },
      ],
    },
    {
      diasAtras: 2,
      ventas: [
        { hora: 16, medio: idEfectivo, lineas: [[1, 3], [2, 2]] },
      ],
    },
  ];

  for (const plan of planes) {
    const fecha = fechaLocal(new Date(Date.now() - plan.diasAtras * 86_400_000));
    const dia = new Date(`${fecha}T00:00:00.000Z`);
    const apertura = new Date(dia.getTime() + 14 * 3_600_000);
    const cierre = new Date(apertura.getTime() + 12 * 3_600_000);

    const ventas = plan.ventas.map((venta) => {
      const lineas = venta.lineas.map(([indice, cantidad]) => {
        const producto = productos[indice];
        return {
          productoId: producto.ID_Producto,
          cantidad,
          precio: Number(producto.Precio_Venta || 0),
        };
      });
      const total = lineas.reduce(
        (suma, linea) => suma + linea.cantidad * linea.precio,
        0,
      );
      return { ...venta, lineas, total };
    });

    const totalVentas = ventas.reduce((suma, venta) => suma + venta.total, 0);
    const efectivoVentas = ventas
      .filter((venta) => venta.medio === idEfectivo)
      .reduce((suma, venta) => suma + venta.total, 0);
    const fondo = 500;

    const corteInfo = await ejecutar(
      env,
      `INSERT INTO Corte_Caja
         (ID_Usuario, Fecha, Fecha_Hora_Apertura, Fecha_Hora_Cierre,
          Fondo_Inicial, Total_Ventas, Total_Surtidos, Saldo,
          Efectivo_Contado, Estado)
       VALUES (?, ?, ?, ?, ?, ?, 0, ?, ?, 'CERRADO')`,
      cajero.ID_Usuario,
      fecha,
      apertura.toISOString(),
      cierre.toISOString(),
      fondo,
      totalVentas,
      totalVentas,
      fondo + efectivoVentas,
    );
    const corteId = corteInfo.meta.last_row_id;

    for (const venta of ventas) {
      const fechaHora = new Date(
        dia.getTime() + venta.hora * 3_600_000,
      ).toISOString();
      const ventaInfo = await ejecutar(
        env,
        `INSERT INTO Venta
           (Fecha_Hora, Total, ID_Metodo_Pago, ID_Usuario, ID_Corte, Concepto)
         VALUES (?, ?, ?, ?, ?, 'VENTA')`,
        fechaHora,
        venta.total,
        venta.medio,
        cajero.ID_Usuario,
        corteId,
      );
      const ventaId = ventaInfo.meta.last_row_id;
      for (const linea of venta.lineas) {
        await ejecutar(
          env,
          `INSERT INTO Detalle_Venta
             (ID_Venta, ID_Producto, Cantidad, Precio_Unitario)
           VALUES (?, ?, ?, ?)`,
          ventaId,
          linea.productoId,
          linea.cantidad,
          linea.precio,
        );
        await ejecutar(
          env,
          'UPDATE Producto SET Existencia = MAX(Existencia - ?, 0) WHERE ID_Producto = ?',
          linea.cantidad,
          linea.productoId,
        );
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Lógica de negocio
// ---------------------------------------------------------------------------

async function getMetodoNombre(env, id) {
  const row = await uno(env, 'SELECT Nombre FROM Metodo_Pago WHERE ID_Metodo_Pago = ?', id);
  return row ? row.Nombre : 'EFECTIVO';
}

async function getMetodoId(env, nombre) {
  const buscado = normalizar(nombre || 'EFECTIVO');
  const row = await uno(env, 'SELECT ID_Metodo_Pago FROM Metodo_Pago WHERE Nombre = ?', buscado);
  if (row) return row.ID_Metodo_Pago;
  const efectivo = await uno(env, 'SELECT ID_Metodo_Pago FROM Metodo_Pago WHERE Nombre = ?', 'EFECTIVO');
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

async function requireSuperusuario(env, solicitanteId) {
  if (esDemo(env)) {
    throw new HttpError(403, 'La administración de usuarios no está disponible en la demo pública');
  }
  const solicitante = await uno(env, 'SELECT * FROM Usuario WHERE ID_Usuario = ?', solicitanteId);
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

async function listProductos(env) {
  const filas = await varios(env, `${PRODUCTO_SELECT} WHERE p.Eliminado = 0 ORDER BY p.Nombre`);
  return filas.map(mapProducto);
}

async function getProducto(env, id) {
  const row = await uno(env, `${PRODUCTO_SELECT} WHERE p.ID_Producto = ? AND p.Eliminado = 0`, id);
  if (!row) throw new HttpError(404, 'Producto no encontrado');
  return mapProducto(row);
}

async function getVentaRow(env, id) {
  return uno(
    env,
    `SELECT v.*, m.Nombre AS Metodo_Nombre
     FROM Venta v
     LEFT JOIN Metodo_Pago m ON m.ID_Metodo_Pago = v.ID_Metodo_Pago
     WHERE v.ID_Venta = ?`,
    id,
  );
}

/** Movimientos de devolución o cancelación ligados a una venta original. */
async function movimientosDeVenta(env, ventaId) {
  return varios(
    env,
    `SELECT Concepto, Total, Motivo
     FROM Venta
     WHERE ID_Venta_Origen = ?
     ORDER BY ID_Venta`,
    ventaId,
  );
}

/** Cantidad ya devuelta de cada producto de una venta. */
async function devueltosPorProducto(env, ventaId) {
  const filas = await varios(
    env,
    `SELECT dv.ID_Producto, SUM(-dv.Cantidad) AS cantidad
     FROM Detalle_Venta dv
     JOIN Venta v ON v.ID_Venta = dv.ID_Venta
     WHERE v.ID_Venta_Origen = ?
       AND v.Concepto IN ('DEVOLUCION', 'CANCELACION')
     GROUP BY dv.ID_Producto`,
    ventaId,
  );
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

async function mapVenta(env, row) {
  const detalles = await varios(
    env,
    `SELECT dv.*, p.Nombre AS Producto_Nombre
     FROM Detalle_Venta dv
     JOIN Producto p ON p.ID_Producto = dv.ID_Producto
     WHERE dv.ID_Venta = ?
     ORDER BY p.Nombre`,
    row.ID_Venta,
  );
  const movimientos = await movimientosDeVenta(env, row.ID_Venta);
  const devuelto = movimientos.reduce(
    (suma, movimiento) => suma + Math.max(0, -Number(movimiento.Total || 0)),
    0,
  );
  const motivo =
    [...movimientos].reverse().find((movimiento) => movimiento.Motivo)?.Motivo || null;
  const metodo = row.Metodo_Nombre || (await getMetodoNombre(env, row.ID_Metodo_Pago));
  return {
    id: row.ID_Venta,
    folio: row.ID_Venta,
    fecha: row.Fecha_Hora,
    medioPago: metodo,
    concepto: row.Concepto || 'VENTA',
    estado: estadoVenta(movimientos),
    total: Number(row.Total || 0),
    devuelto,
    motivo,
    devueltoPorProducto: await devueltosPorProducto(env, row.ID_Venta),
    lineas: detalles.map((detalle) => ({
      productoId: detalle.ID_Producto,
      producto: detalle.Producto_Nombre,
      cantidad: detalle.Cantidad,
      precioUnitario: Number(detalle.Precio_Unitario || 0),
    })),
  };
}

/** Devuelve las líneas originales de una venta con su precio de cobro. */
async function lineasOriginales(env, ventaId) {
  const filas = await varios(
    env,
    `SELECT dv.ID_Producto, dv.Cantidad, dv.Precio_Unitario,
            p.Nombre AS Producto_Nombre
     FROM Detalle_Venta dv
     JOIN Producto p ON p.ID_Producto = dv.ID_Producto
     WHERE dv.ID_Venta = ?
     ORDER BY p.Nombre`,
    ventaId,
  );
  return filas.map((fila) => ({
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
async function registrarMovimientoVenta(
  env,
  { ventaOriginal, concepto, motivo, usuarioId, lineas },
) {
  const total = lineas.reduce(
    (suma, linea) => suma + linea.cantidad * linea.precioUnitario,
    0,
  );
  const corte = await getOrCreateOpenCorte(env, usuarioId);
  const info = await ejecutar(
    env,
    `INSERT INTO Venta
       (Fecha_Hora, Total, ID_Metodo_Pago, ID_Usuario, ID_Corte,
        Concepto, ID_Venta_Origen, Motivo)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
    new Date().toISOString(),
    -total,
    ventaOriginal.ID_Metodo_Pago,
    usuarioId,
    corte.ID_Corte,
    concepto,
    ventaOriginal.ID_Venta,
    motivo,
  );
  const ventaId = info.meta.last_row_id;
  const sentencias = lineas.flatMap((linea) => [
    env.DB.prepare(
      `INSERT INTO Detalle_Venta (ID_Venta, ID_Producto, Cantidad, Precio_Unitario)
       VALUES (?, ?, ?, ?)`,
    ).bind(ventaId, linea.productoId, -linea.cantidad, linea.precioUnitario),
    env.DB.prepare(
      'UPDATE Producto SET Existencia = Existencia + ? WHERE ID_Producto = ?',
    ).bind(linea.cantidad, linea.productoId),
  ]);
  if (sentencias.length > 0) await env.DB.batch(sentencias);
  return ventaId;
}

async function mapSurtido(env, row) {
  const detalles = await varios(
    env,
    `SELECT ds.*, p.Nombre AS Producto_Nombre
     FROM Detalle_Surtido ds
     JOIN Producto p ON p.ID_Producto = ds.ID_Producto
     WHERE ds.ID_Surtido = ?
     ORDER BY p.Nombre`,
    row.ID_Surtido,
  );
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

async function computeCorteTotales(env, corteId) {
  const totales = {};
  const conteos = {};
  for (const metodo of await varios(env, 'SELECT Nombre FROM Metodo_Pago ORDER BY ID_Metodo_Pago')) {
    totales[metodo.Nombre] = 0;
    conteos[metodo.Nombre] = 0;
  }
  const filas = await varios(
    env,
    `SELECT ID_Metodo_Pago,
            SUM(CASE WHEN Total > 0 THEN 1 ELSE 0 END) AS num,
            COALESCE(SUM(Total), 0) AS total
     FROM Venta
     WHERE ID_Corte = ?
     GROUP BY ID_Metodo_Pago`,
    corteId,
  );
  let numPagos = 0;
  let totalVentas = 0;
  for (const fila of filas) {
    const nombre = await getMetodoNombre(env, fila.ID_Metodo_Pago);
    totales[nombre] = Number(fila.total || 0);
    conteos[nombre] = Number(fila.num || 0);
    numPagos += fila.num;
    totalVentas += Number(fila.total || 0);
  }
  return { totales, conteos, numPagos, totalVentas };
}

async function mapCorte(env, row) {
  const { totales, conteos, numPagos, totalVentas } = await computeCorteTotales(env, row.ID_Corte);
  const limite = row.Fecha_Hora_Cierre || new Date().toISOString();
  const surtidos = await uno(
    env,
    `SELECT COALESCE(SUM(Total), 0) AS total
     FROM Surtido
     WHERE Fecha_Hora >= ? AND Fecha_Hora <= ?`,
    row.Fecha_Hora_Apertura,
    limite,
  );
  const totalSurtidos = Number(surtidos?.total || 0);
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
    efectivoEsperado: Number(row.Fondo_Inicial || 0) + Number(totales.EFECTIVO || 0),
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

async function listarCortes(env, limite) {
  const filasCorte = await varios(
    env,
    `SELECT c.*, u.Nombre_Completo AS Usuario_Nombre
     FROM Corte_Caja c
     LEFT JOIN Usuario u ON u.ID_Usuario = c.ID_Usuario
     WHERE c.Estado = 'CERRADO'
     ORDER BY c.Fecha_Hora_Apertura DESC, c.ID_Corte DESC
     LIMIT ?`,
    limite,
  );
  if (filasCorte.length === 0) return [];

  const metodos = (
    await varios(env, 'SELECT Nombre FROM Metodo_Pago ORDER BY ID_Metodo_Pago')
  ).map((metodo) => metodo.Nombre);
  const filasTotales = await varios(
    env,
    `SELECT c.ID_Corte, m.Nombre AS metodo,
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
     GROUP BY c.ID_Corte, m.Nombre`,
    limite,
  );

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

async function detalleCorte(env, id) {
  const row = await uno(
    env,
    `SELECT c.*, u.Nombre_Completo AS Usuario_Nombre
     FROM Corte_Caja c
     LEFT JOIN Usuario u ON u.ID_Usuario = c.ID_Usuario
     WHERE c.ID_Corte = ?`,
    id,
  );
  if (!row) throw new HttpError(404, 'Corte no encontrado');

  const filasVenta = await varios(
    env,
    `SELECT v.ID_Venta, v.Fecha_Hora, v.Total, v.Concepto, v.ID_Metodo_Pago,
            v.ID_Venta_Origen, v.Motivo,
            m.Nombre AS Metodo_Nombre,
            dv.ID_Producto, dv.Cantidad, dv.Precio_Unitario,
            p.Nombre AS Producto_Nombre
     FROM Venta v
     LEFT JOIN Metodo_Pago m ON m.ID_Metodo_Pago = v.ID_Metodo_Pago
     LEFT JOIN Detalle_Venta dv ON dv.ID_Venta = v.ID_Venta
     LEFT JOIN Producto p ON p.ID_Producto = dv.ID_Producto
     WHERE v.ID_Corte = ?
     ORDER BY v.Fecha_Hora ASC, v.ID_Venta ASC, p.Nombre`,
    id,
  );

  const ventas = new Map();
  for (const fila of filasVenta) {
    let venta = ventas.get(fila.ID_Venta);
    if (!venta) {
      venta = {
        id: fila.ID_Venta,
        folio: fila.ID_Venta,
        fecha: fila.Fecha_Hora,
        medioPago:
          fila.Metodo_Nombre || (await getMetodoNombre(env, fila.ID_Metodo_Pago)),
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
    ...(await mapCorte(env, row)),
    usuario: row.Usuario_Nombre || '',
    ventas: [...ventas.values()],
  };
}

async function getOpenCorte(env) {
  return uno(env, "SELECT * FROM Corte_Caja WHERE Estado = 'ABIERTO' ORDER BY ID_Corte DESC LIMIT 1");
}

async function getOrCreateOpenCorte(env, usuarioId = 1) {
  let corte = await getOpenCorte(env);
  if (!corte) {
    const ahora = new Date().toISOString();
    const info = await ejecutar(
      env,
      `INSERT INTO Corte_Caja
         (ID_Usuario, Fecha, Fecha_Hora_Apertura, Fondo_Inicial, Estado)
       VALUES (?, ?, ?, 500, 'ABIERTO')`,
      usuarioId,
      fechaLocal(),
      ahora,
    );
    corte = await uno(env, 'SELECT * FROM Corte_Caja WHERE ID_Corte = ?', info.meta.last_row_id);
  }
  return corte;
}

async function getCaja(env, usuarioId = 1) {
  const corte = await getOrCreateOpenCorte(env, usuarioId);
  const ventas = await varios(
    env,
    `SELECT v.*, m.Nombre AS Metodo_Nombre
     FROM Venta v
     LEFT JOIN Metodo_Pago m ON m.ID_Metodo_Pago = v.ID_Metodo_Pago
     WHERE v.ID_Corte = ?
     ORDER BY v.Fecha_Hora ASC`,
    corte.ID_Corte,
  );
  const pagos = ventas.map((venta) => ({
    id: venta.ID_Venta,
    folio: venta.ID_Venta,
    fecha: venta.Fecha_Hora,
    medio: venta.Metodo_Nombre || 'EFECTIVO',
    total: Number(venta.Total || 0),
    concepto: venta.Concepto || 'VENTA',
    recibido: null,
    referencia: null,
    esCredito: false,
  }));
  const { totales, numPagos, totalVentas } = await computeCorteTotales(env, corte.ID_Corte);
  const surtidos = await uno(
    env,
    'SELECT COALESCE(SUM(Total), 0) AS total FROM Surtido WHERE Fecha_Hora >= ?',
    corte.Fecha_Hora_Apertura,
  );
  const totalSurtidos = Number(surtidos?.total || 0);
  const ultimoCorte = await uno(
    env,
    "SELECT * FROM Corte_Caja WHERE Estado = 'CERRADO' ORDER BY ID_Corte DESC LIMIT 1",
  );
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
    ultimoCorte: ultimoCorte ? await mapCorte(env, ultimoCorte) : null,
  };
}

async function buscarOCrearProveedor(env, nombre) {
  const limpio = normalizar(nombre);
  if (!limpio) return null;
  let row = await uno(env, 'SELECT * FROM Proveedor WHERE Nombre = ?', limpio);
  if (!row) {
    const info = await ejecutar(env, 'INSERT INTO Proveedor (Nombre) VALUES (?)', limpio);
    row = await uno(env, 'SELECT * FROM Proveedor WHERE ID_Proveedor = ?', info.meta.last_row_id);
  }
  return row;
}

async function limitarLogin(env, request) {
  const ip = request.headers.get('CF-Connecting-IP') || 'desconocida';
  const ahora = Date.now();
  const registro = await uno(env, 'SELECT Inicio, Total FROM Login_Intento WHERE IP = ?', ip);
  if (!registro || ahora - registro.Inicio > LOGIN_WINDOW_MS) {
    await ejecutar(
      env,
      `INSERT INTO Login_Intento (IP, Inicio, Total) VALUES (?, ?, 1)
       ON CONFLICT(IP) DO UPDATE SET Inicio = excluded.Inicio, Total = 1`,
      ip,
      ahora,
    );
    return;
  }
  if (registro.Total + 1 > LOGIN_MAX_INTENTOS) {
    throw new HttpError(429, 'Demasiados intentos de acceso. Espera un minuto.');
  }
  await ejecutar(env, 'UPDATE Login_Intento SET Total = Total + 1 WHERE IP = ?', ip);
}

/** Limita cuántas cuentas nuevas puede crear una misma IP en un minuto. */
async function limitarRegistro(env, request) {
  const ip = `registro|${request.headers.get('CF-Connecting-IP') || 'desconocida'}`;
  const ahora = Date.now();
  const registro = await uno(env, 'SELECT Inicio, Total FROM Login_Intento WHERE IP = ?', ip);
  if (!registro || ahora - registro.Inicio > LOGIN_WINDOW_MS) {
    await ejecutar(
      env,
      `INSERT INTO Login_Intento (IP, Inicio, Total) VALUES (?, ?, 1)
       ON CONFLICT(IP) DO UPDATE SET Inicio = excluded.Inicio, Total = 1`,
      ip,
      ahora,
    );
    return;
  }
  if (registro.Total + 1 > REGISTRO_MAX_INTENTOS) {
    throw new HttpError(429, 'Demasiados registros. Espera un minuto.');
  }
  await ejecutar(env, 'UPDATE Login_Intento SET Total = Total + 1 WHERE IP = ?', ip);
}

// ---------------------------------------------------------------------------
// Rutas
// ---------------------------------------------------------------------------

async function manejar(request, env) {
  if (request.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }

  const url = new URL(request.url);
  const path = url.pathname.replace(/\/+$/, '') || '/';
  const method = request.method || 'GET';

  await ensureReady(env);

  if (method === 'GET' && path === '/api/health') {
    return json(200, {
      ok: true,
      servicio: 'punto-de-venta-api',
      demo: esDemo(env),
      fecha: new Date().toISOString(),
    });
  }

  // Autenticación
  if (method === 'POST' && path === '/api/auth/login') {
    await limitarLogin(env, request);
    const body = await readJson(request);
    const usuario = requireString(body.usuario, 'usuario', 30);
    const contrasena = String(body.contrasena || '');
    const row = await uno(env, 'SELECT * FROM Usuario WHERE Nombre_Usuario = ?', usuario);
    if (!row || !(await verifyPassword(contrasena, row.Contrasena))) {
      throw new HttpError(401, 'Usuario o contraseña incorrectos');
    }
    return json(200, mapUsuario(row));
  }

  if (method === 'POST' && path === '/api/auth/registro') {
    await limitarRegistro(env, request);
    const body = await readJson(request);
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
    const totalUsuarios = await uno(env, 'SELECT COUNT(*) AS total FROM Usuario');
    if (Number(totalUsuarios?.total || 0) >= MAX_CUENTAS) {
      throw new HttpError(
        429,
        'La demo alcanzó el límite de cuentas. Usa una cuenta existente.',
      );
    }
    const existente = await uno(
      env,
      'SELECT ID_Usuario FROM Usuario WHERE Nombre_Usuario = ?',
      usuario,
    );
    if (existente) {
      throw new HttpError(409, 'Ese usuario ya existe. Elige otro nombre.');
    }
    const info = await ejecutar(
      env,
      `INSERT INTO Usuario (Nombre_Usuario, Contrasena, Nombre_Completo, Rol)
       VALUES (?, ?, ?, 'USUARIO')`,
      usuario,
      await hashPassword(contrasena),
      nombreCompleto,
    );
    const row = await uno(
      env,
      'SELECT * FROM Usuario WHERE ID_Usuario = ?',
      info.meta.last_row_id,
    );
    return json(201, mapUsuario(row));
  }

  // Usuarios (solo superusuario)
  if (method === 'GET' && path === '/api/usuarios') {
    const solicitanteId = requireInt(
      url.searchParams.get('solicitanteId') ?? url.searchParams.get('usuarioId'),
      'solicitanteId',
      1,
    );
    await requireSuperusuario(env, solicitanteId);
    const usuarios = await varios(env, 'SELECT * FROM Usuario ORDER BY Nombre_Usuario');
    return json(200, usuarios.map(mapUsuario));
  }

  if (method === 'POST' && path === '/api/usuarios') {
    const body = await readJson(request);
    const solicitanteId = requireInt(body.solicitanteId ?? body.usuarioId, 'solicitanteId', 1);
    await requireSuperusuario(env, solicitanteId);

    const usuario = requireString(body.usuario, 'usuario', 30);
    const contrasena = requireString(body.contrasena, 'contrasena', 100);
    const nombreCompleto = requireString(body.nombreCompleto, 'nombreCompleto', 100);
    const rol = normalizar(requireString(body.rol ?? 'USUARIO', 'rol', 30));
    const rolesValidos = ['ADMINISTRADOR', 'SUPERUSUARIO', 'USUARIO'];
    if (!rolesValidos.includes(rol)) {
      throw new HttpError(400, 'Rol inválido. Usa ADMINISTRADOR, SUPERUSUARIO o USUARIO');
    }

    const existente = await uno(env, 'SELECT ID_Usuario FROM Usuario WHERE Nombre_Usuario = ?', usuario);
    if (existente) throw new HttpError(409, 'Ya existe un usuario con ese nombre');

    const info = await ejecutar(
      env,
      `INSERT INTO Usuario (Nombre_Usuario, Contrasena, Nombre_Completo, Rol)
       VALUES (?, ?, ?, ?)`,
      usuario,
      await hashPassword(contrasena),
      nombreCompleto,
      rol,
    );
    const row = await uno(env, 'SELECT * FROM Usuario WHERE ID_Usuario = ?', info.meta.last_row_id);
    return json(201, mapUsuario(row));
  }

  // Productos
  if (method === 'GET' && path === '/api/productos') {
    return json(200, await listProductos(env));
  }

  if (method === 'POST' && path === '/api/productos') {
    const body = await readJson(request);
    const nombre = normalizar(requireString(body.nombre, 'nombre', 50));
    const existente = await uno(env, 'SELECT ID_Producto FROM Producto WHERE Nombre = ?', nombre);
    if (existente) throw new HttpError(409, 'Ya existe un producto con ese nombre');

    const proveedor = await buscarOCrearProveedor(env, body.marca);
    const descripcion = String(body.descripcion || '').trim().slice(0, 150);
    const precio = requireNumber(body.precio ?? 0, 'precio');
    const stockMinimo = requireInt(body.stockMinimo ?? 0, 'stockMinimo');
    const stockMaximo = requireInt(body.stockMaximo ?? 50, 'stockMaximo');
    const cantidad = requireInt(body.cantidadInicial ?? 0, 'cantidadInicial');
    if (precio < 0) throw new HttpError(400, 'El precio no puede ser negativo');
    if (stockMaximo < stockMinimo) throw new HttpError(400, 'El stock máximo no puede ser menor al mínimo');
    if (cantidad > stockMaximo) throw new HttpError(400, 'La cantidad inicial supera el stock máximo');

    const info = await ejecutar(
      env,
      `INSERT INTO Producto
         (ID_Proveedor, Nombre, Descripcion, Precio_Venta, Existencia, Stock_Minimo, Stock_Maximo, Activo)
       VALUES (?, ?, ?, ?, ?, ?, ?, 1)`,
      proveedor?.ID_Proveedor ?? null,
      nombre,
      descripcion,
      precio,
      cantidad,
      stockMinimo,
      stockMaximo,
    );
    return json(201, await getProducto(env, info.meta.last_row_id));
  }

  let match = path.match(/^\/api\/productos\/(\d+)\/stock-minimo$/);
  if (method === 'PATCH' && match) {
    const id = Number(match[1]);
    const body = await readJson(request);
    const producto = await getProducto(env, id);
    const stockMinimo = requireInt(body.stockMinimo, 'stockMinimo');
    if (stockMinimo > producto.stockMaximo) {
      throw new HttpError(400, 'El stock mínimo no puede superar el stock máximo');
    }
    await ejecutar(env, 'UPDATE Producto SET Stock_Minimo = ? WHERE ID_Producto = ?', stockMinimo, id);
    return json(200, await getProducto(env, id));
  }

  match = path.match(/^\/api\/productos\/(\d+)\/baja$/);
  if (method === 'POST' && match) {
    const id = Number(match[1]);
    const body = await readJson(request);
    const producto = await getProducto(env, id);
    const tipo = normalizar(body.tipo || 'PARCIAL');
    const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
    if (!['PARCIAL', 'TOTAL'].includes(tipo)) {
      throw new HttpError(400, 'El tipo de baja debe ser PARCIAL o TOTAL');
    }
    const cantidad = tipo === 'TOTAL' ? producto.cantidad : requireInt(body.cantidad, 'cantidad', 1);
    if (cantidad > producto.cantidad) {
      throw new HttpError(400, `Solo hay ${producto.cantidad} piezas disponibles`);
    }
    if (cantidad <= 0) throw new HttpError(400, 'No hay piezas por dar de baja');

    await env.DB.batch([
      env.DB.prepare('UPDATE Producto SET Existencia = Existencia - ? WHERE ID_Producto = ?').bind(
        cantidad,
        id,
      ),
      env.DB.prepare(
        `INSERT INTO Baja_Producto (ID_Producto, ID_Usuario, Fecha_Hora, Cantidad, Tipo_Baja)
         VALUES (?, ?, ?, ?, ?)`,
      ).bind(id, usuarioId, new Date().toISOString(), cantidad, tipo),
    ]);
    return json(200, await getProducto(env, id));
  }

  match = path.match(/^\/api\/productos\/(\d+)\/baja-temporal$/);
  if (method === 'POST' && match) {
    const id = Number(match[1]);
    const body = await readJson(request);
    const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
    const producto = await getProducto(env, id);
    await env.DB.batch([
      env.DB.prepare('UPDATE Producto SET Activo = 0 WHERE ID_Producto = ?').bind(id),
      env.DB.prepare(
        `INSERT INTO Baja_Producto (ID_Producto, ID_Usuario, Fecha_Hora, Cantidad, Tipo_Baja)
         VALUES (?, ?, ?, ?, 'TEMPORAL')`,
      ).bind(id, usuarioId, new Date().toISOString(), producto.cantidad),
    ]);
    return json(200, await getProducto(env, id));
  }

  match = path.match(/^\/api\/productos\/(\d+)\/reactivar$/);
  if (method === 'POST' && match) {
    const id = Number(match[1]);
    await getProducto(env, id);
    await ejecutar(env, 'UPDATE Producto SET Activo = 1 WHERE ID_Producto = ?', id);
    return json(200, await getProducto(env, id));
  }

  match = path.match(/^\/api\/productos\/(\d+)$/);
  if (method === 'DELETE' && match) {
    const id = Number(match[1]);
    await getProducto(env, id);
    await ejecutar(env, 'UPDATE Producto SET Eliminado = 1, Activo = 0 WHERE ID_Producto = ?', id);
    return json(200, { ok: true, id });
  }

  // Proveedores
  if (method === 'GET' && path === '/api/proveedores') {
    const proveedores = await varios(env, 'SELECT * FROM Proveedor ORDER BY Nombre');
    const productos = await listProductos(env);
    return json(
      200,
      proveedores.map((proveedor) => ({
        id: proveedor.ID_Proveedor,
        nombre: proveedor.Nombre,
        productos: productos.filter((producto) => producto.proveedorId === proveedor.ID_Proveedor),
      })),
    );
  }

  if (method === 'POST' && path === '/api/proveedores') {
    const body = await readJson(request);
    const nombre = normalizar(requireString(body.nombre, 'nombre', 50));
    const existente = await uno(env, 'SELECT * FROM Proveedor WHERE Nombre = ?', nombre);
    if (existente) {
      return json(200, { id: existente.ID_Proveedor, nombre: existente.Nombre, productos: [] });
    }
    const info = await ejecutar(env, 'INSERT INTO Proveedor (Nombre) VALUES (?)', nombre);
    return json(201, { id: info.meta.last_row_id, nombre, productos: [] });
  }

  match = path.match(/^\/api\/proveedores\/(\d+)$/);
  if (method === 'DELETE' && match) {
    const id = Number(match[1]);
    const proveedor = await uno(env, 'SELECT * FROM Proveedor WHERE ID_Proveedor = ?', id);
    if (!proveedor) throw new HttpError(404, 'Proveedor no encontrado');
    const productos = await uno(
      env,
      'SELECT COUNT(*) AS total FROM Producto WHERE ID_Proveedor = ? AND Eliminado = 0',
      id,
    );
    if (productos.total > 0) {
      throw new HttpError(409, 'No se puede eliminar un proveedor con productos asociados');
    }
    await ejecutar(env, 'DELETE FROM Proveedor WHERE ID_Proveedor = ?', id);
    return json(200, { ok: true, id });
  }

  // Surtidos
  if (method === 'GET' && path === '/api/surtidos') {
    const surtidos = await varios(
      env,
      `SELECT s.*, pr.Nombre AS Proveedor_Nombre
       FROM Surtido s
       JOIN Proveedor pr ON pr.ID_Proveedor = s.ID_Proveedor
       ORDER BY s.Fecha_Hora DESC, s.ID_Surtido DESC`,
    );
    const salida = [];
    for (const surtido of surtidos) salida.push(await mapSurtido(env, surtido));
    return json(200, salida);
  }

  if (method === 'POST' && path === '/api/surtidos') {
    const body = await readJson(request);
    const proveedorId = requireInt(body.proveedorId, 'proveedorId', 1);
    const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
    const metodoPagoId = requireInt(
      body.metodoPagoId ?? (await getMetodoId(env, 'EFECTIVO')),
      'metodoPagoId',
      1,
    );
    const lineas = Array.isArray(body.lineas) ? body.lineas : [];
    if (lineas.length === 0) throw new HttpError(400, 'El surtido debe incluir al menos un producto');

    const proveedor = await uno(env, 'SELECT * FROM Proveedor WHERE ID_Proveedor = ?', proveedorId);
    if (!proveedor) throw new HttpError(404, 'Proveedor no encontrado');

    const normalizadas = [];
    for (const linea of lineas) {
      const producto = await getProducto(env, requireInt(linea.productoId, 'productoId', 1));
      normalizadas.push({
        productoId: producto.id,
        cantidad: requireInt(linea.cantidad, 'cantidad', 1),
        costoUnitario: requireNumber(linea.costoUnitario ?? 0, 'costoUnitario'),
      });
    }
    const total =
      body.total !== undefined && body.total !== null
        ? requireNumber(body.total, 'total')
        : normalizadas.reduce((suma, linea) => suma + linea.cantidad * linea.costoUnitario, 0);
    if (total < 0) throw new HttpError(400, 'El total no puede ser negativo');

    const sentencias = [
      env.DB.prepare(
        `INSERT INTO Surtido (ID_Proveedor, ID_Usuario, ID_Metodo_Pago, Fecha_Hora, Total)
         VALUES (?, ?, ?, ?, ?)`,
      ).bind(proveedorId, usuarioId, metodoPagoId, new Date().toISOString(), total),
      ...normalizadas.flatMap((linea) => [
        env.DB.prepare(
          `INSERT INTO Detalle_Surtido (ID_Surtido, ID_Producto, Cantidad, Costo_Unitario)
           SELECT MAX(ID_Surtido), ?, ?, ? FROM Surtido`,
        ).bind(linea.productoId, linea.cantidad, linea.costoUnitario),
        env.DB.prepare('UPDATE Producto SET Existencia = Existencia + ? WHERE ID_Producto = ?').bind(
          linea.cantidad,
          linea.productoId,
        ),
      ]),
    ];
    const resultados = await env.DB.batch(sentencias);
    const surtidoId = resultados[0].meta.last_row_id;
    const row = await uno(
      env,
      `SELECT s.*, pr.Nombre AS Proveedor_Nombre
       FROM Surtido s JOIN Proveedor pr ON pr.ID_Proveedor = s.ID_Proveedor
       WHERE s.ID_Surtido = ?`,
      surtidoId,
    );
    return json(201, await mapSurtido(env, row));
  }

  match = path.match(/^\/api\/surtidos\/(\d+)$/);
  if (method === 'PUT' && match) {
    const id = Number(match[1]);
    const body = await readJson(request);
    const actual = await uno(env, 'SELECT * FROM Surtido WHERE ID_Surtido = ?', id);
    if (!actual) throw new HttpError(404, 'Surtido no encontrado');

    const proveedorId = requireInt(body.proveedorId ?? actual.ID_Proveedor, 'proveedorId', 1);
    const lineas = Array.isArray(body.lineas) ? body.lineas : [];
    if (lineas.length === 0) throw new HttpError(400, 'El surtido debe incluir al menos un producto');
    const normalizadas = [];
    for (const linea of lineas) {
      const producto = await getProducto(env, requireInt(linea.productoId, 'productoId', 1));
      normalizadas.push({
        productoId: producto.id,
        cantidad: requireInt(linea.cantidad, 'cantidad', 1),
        costoUnitario: requireNumber(linea.costoUnitario ?? 0, 'costoUnitario'),
      });
    }
    const total =
      body.total !== undefined && body.total !== null
        ? requireNumber(body.total, 'total')
        : normalizadas.reduce((suma, linea) => suma + linea.cantidad * linea.costoUnitario, 0);

    const anteriores = await varios(env, 'SELECT * FROM Detalle_Surtido WHERE ID_Surtido = ?', id);
    for (const anterior of anteriores) {
      const producto = await uno(
        env,
        'SELECT Existencia FROM Producto WHERE ID_Producto = ?',
        anterior.ID_Producto,
      );
      if (producto && producto.Existencia < anterior.Cantidad) {
        throw new HttpError(409, 'No hay existencias suficientes para revertir el surtido anterior');
      }
    }

    const sentencias = [
      ...anteriores.map((anterior) =>
        env.DB.prepare('UPDATE Producto SET Existencia = Existencia - ? WHERE ID_Producto = ?').bind(
          anterior.Cantidad,
          anterior.ID_Producto,
        ),
      ),
      env.DB.prepare('DELETE FROM Detalle_Surtido WHERE ID_Surtido = ?').bind(id),
      ...normalizadas.flatMap((linea) => [
        env.DB.prepare(
          `INSERT INTO Detalle_Surtido (ID_Surtido, ID_Producto, Cantidad, Costo_Unitario)
           VALUES (?, ?, ?, ?)`,
        ).bind(id, linea.productoId, linea.cantidad, linea.costoUnitario),
        env.DB.prepare('UPDATE Producto SET Existencia = Existencia + ? WHERE ID_Producto = ?').bind(
          linea.cantidad,
          linea.productoId,
        ),
      ]),
      env.DB.prepare('UPDATE Surtido SET ID_Proveedor = ?, Total = ? WHERE ID_Surtido = ?').bind(
        proveedorId,
        total,
        id,
      ),
    ];
    await env.DB.batch(sentencias);

    const row = await uno(
      env,
      `SELECT s.*, pr.Nombre AS Proveedor_Nombre
       FROM Surtido s JOIN Proveedor pr ON pr.ID_Proveedor = s.ID_Proveedor
       WHERE s.ID_Surtido = ?`,
      id,
    );
    return json(200, await mapSurtido(env, row));
  }

  // Ventas
  if (method === 'GET' && path === '/api/ventas') {
    const condiciones = ["COALESCE(v.Concepto, 'VENTA') = 'VENTA'"];
    const parametros = [];

    const fecha = url.searchParams.get('fecha');
    if (fecha) {
      validarFecha(fecha, 'fecha');
      condiciones.push(`date(v.Fecha_Hora, '${OFFSET_SQL}') = ?`);
      parametros.push(fecha);
    } else {
      const hoy = fechaLocal();
      const desde = validarFecha(url.searchParams.get('desde') || hoy, 'desde');
      const hasta = validarFecha(url.searchParams.get('hasta') || hoy, 'hasta');
      condiciones.push(`date(v.Fecha_Hora, '${OFFSET_SQL}') >= ?`);
      parametros.push(desde);
      condiciones.push(`date(v.Fecha_Hora, '${OFFSET_SQL}') <= ?`);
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
    const ventas = await varios(
      env,
      `SELECT v.*, m.Nombre AS Metodo_Nombre
       FROM Venta v
       LEFT JOIN Metodo_Pago m ON m.ID_Metodo_Pago = v.ID_Metodo_Pago
       WHERE ${condiciones.join(' AND ')}
       ORDER BY v.Fecha_Hora DESC, v.ID_Venta DESC
       LIMIT ?`,
      ...parametros,
      limite,
    );
    const salida = [];
    for (const venta of ventas) salida.push(await mapVenta(env, venta));
    return json(200, salida);
  }

  const ventaMatch = path.match(/^\/api\/ventas\/(\d+)$/);
  if (method === 'GET' && ventaMatch) {
    const row = await getVentaRow(env, Number(ventaMatch[1]));
    if (!row) throw new HttpError(404, 'Venta no encontrada');
    return json(200, await mapVenta(env, row));
  }

  const devolucionMatch = path.match(/^\/api\/ventas\/(\d+)\/devolucion$/);
  if (method === 'POST' && devolucionMatch) {
    const ventaId = Number(devolucionMatch[1]);
    const body = await readJson(request);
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

    const ventaOriginal = await getVentaRow(env, ventaId);
    if (!ventaOriginal) throw new HttpError(404, 'Venta no encontrada');
    if ((ventaOriginal.Concepto || 'VENTA') !== 'VENTA') {
      throw new HttpError(400, 'Solo se pueden devolver ventas');
    }
    const movimientos = await movimientosDeVenta(env, ventaId);
    if (movimientos.some((movimiento) => movimiento.Concepto === 'CANCELACION')) {
      throw new HttpError(409, 'La venta está cancelada y ya no admite devoluciones');
    }

    const originales = new Map(
      (await lineasOriginales(env, ventaId)).map((linea) => [linea.productoId, linea]),
    );
    const devueltos = await devueltosPorProducto(env, ventaId);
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

    const movimientoId = await registrarMovimientoVenta(env, {
      ventaOriginal,
      concepto: 'DEVOLUCION',
      motivo,
      usuarioId,
      lineas,
    });
    return json(201, {
      venta: await mapVenta(env, await getVentaRow(env, ventaId)),
      movimiento: await mapVenta(env, await getVentaRow(env, movimientoId)),
    });
  }

  const cancelacionMatch = path.match(/^\/api\/ventas\/(\d+)\/cancelar$/);
  if (method === 'POST' && cancelacionMatch) {
    const ventaId = Number(cancelacionMatch[1]);
    const body = await readJson(request);
    const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
    const motivo = requireString(body.motivo, 'motivo', 200);

    const ventaOriginal = await getVentaRow(env, ventaId);
    if (!ventaOriginal) throw new HttpError(404, 'Venta no encontrada');
    if ((ventaOriginal.Concepto || 'VENTA') !== 'VENTA') {
      throw new HttpError(400, 'Solo se pueden cancelar ventas');
    }
    const movimientos = await movimientosDeVenta(env, ventaId);
    if (movimientos.some((movimiento) => movimiento.Concepto === 'CANCELACION')) {
      throw new HttpError(409, 'La venta ya está cancelada');
    }

    const devueltos = await devueltosPorProducto(env, ventaId);
    const lineas = (await lineasOriginales(env, ventaId))
      .map((linea) => ({
        ...linea,
        cantidad: linea.cantidad - Number(devueltos[linea.productoId] || 0),
      }))
      .filter((linea) => linea.cantidad > 0);
    if (lineas.length === 0) {
      throw new HttpError(409, 'La venta ya fue devuelta por completo');
    }

    const movimientoId = await registrarMovimientoVenta(env, {
      ventaOriginal,
      concepto: 'CANCELACION',
      motivo,
      usuarioId,
      lineas,
    });
    return json(201, {
      venta: await mapVenta(env, await getVentaRow(env, ventaId)),
      movimiento: await mapVenta(env, await getVentaRow(env, movimientoId)),
    });
  }

  if (method === 'POST' && path === '/api/ventas') {
    const body = await readJson(request);
    const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
    const metodoPagoId = requireInt(
      body.metodoPagoId ?? (await getMetodoId(env, body.medioPago)),
      'metodoPagoId',
      1,
    );
    const lineas = Array.isArray(body.lineas) ? body.lineas : [];
    if (lineas.length === 0) throw new HttpError(400, 'La venta debe incluir al menos un producto');

    const normalizadas = [];
    for (const linea of lineas) {
      const producto = await getProducto(env, requireInt(linea.productoId, 'productoId', 1));
      const cantidad = requireInt(linea.cantidad, 'cantidad', 1);
      if (!producto.activo) throw new HttpError(409, `${producto.nombre} no está disponible`);
      if (cantidad > producto.cantidad) {
        throw new HttpError(409, `Solo hay ${producto.cantidad} piezas de ${producto.nombre}`);
      }
      normalizadas.push({
        productoId: producto.id,
        cantidad,
        precioUnitario: requireNumber(linea.precioUnitario ?? producto.precio, 'precioUnitario'),
      });
    }
    const total = normalizadas.reduce(
      (suma, linea) => suma + linea.cantidad * linea.precioUnitario,
      0,
    );

    const corte = await getOrCreateOpenCorte(env, usuarioId);
    const sentencias = [
      env.DB.prepare(
        `INSERT INTO Venta (Fecha_Hora, Total, ID_Metodo_Pago, ID_Usuario, ID_Corte)
         VALUES (?, ?, ?, ?, ?)`,
      ).bind(new Date().toISOString(), total, metodoPagoId, usuarioId, corte.ID_Corte),
      ...normalizadas.flatMap((linea) => [
        env.DB.prepare(
          `INSERT INTO Detalle_Venta (ID_Venta, ID_Producto, Cantidad, Precio_Unitario)
           SELECT MAX(ID_Venta), ?, ?, ? FROM Venta`,
        ).bind(linea.productoId, linea.cantidad, linea.precioUnitario),
        env.DB.prepare('UPDATE Producto SET Existencia = Existencia - ? WHERE ID_Producto = ?').bind(
          linea.cantidad,
          linea.productoId,
        ),
      ]),
    ];
    const resultados = await env.DB.batch(sentencias);
    const ventaId = resultados[0].meta.last_row_id;
    const row = await uno(
      env,
      `SELECT v.*, m.Nombre AS Metodo_Nombre
       FROM Venta v LEFT JOIN Metodo_Pago m ON m.ID_Metodo_Pago = v.ID_Metodo_Pago
       WHERE v.ID_Venta = ?`,
      ventaId,
    );
    return json(201, await mapVenta(env, row));
  }

  // Caja
  if (method === 'GET' && path === '/api/caja/actual') {
    const usuarioId = Number(url.searchParams.get('usuarioId') || 1);
    return json(200, await getCaja(env, usuarioId));
  }

  if (method === 'PATCH' && path === '/api/caja/fondo') {
    const body = await readJson(request);
    const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
    const fondo = requireNumber(body.fondoInicial, 'fondoInicial');
    if (fondo < 0) throw new HttpError(400, 'El fondo no puede ser negativo');
    const corte = await getOrCreateOpenCorte(env, usuarioId);
    await ejecutar(env, 'UPDATE Corte_Caja SET Fondo_Inicial = ? WHERE ID_Corte = ?', fondo, corte.ID_Corte);
    return json(200, await getCaja(env, usuarioId));
  }

  if (method === 'POST' && path === '/api/caja/pagos') {
    const body = await readJson(request);
    const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
    const metodoPagoId = requireInt(
      body.metodoPagoId ?? (await getMetodoId(env, body.medioPago)),
      'metodoPagoId',
      1,
    );
    const total = requireNumber(body.total, 'total');
    if (total <= 0) throw new HttpError(400, 'El total debe ser mayor a cero');
    const corte = await getOrCreateOpenCorte(env, usuarioId);
    const info = await ejecutar(
      env,
      `INSERT INTO Venta (Fecha_Hora, Total, ID_Metodo_Pago, ID_Usuario, ID_Corte, Concepto)
       VALUES (?, ?, ?, ?, ?, 'PAGO')`,
      new Date().toISOString(),
      total,
      metodoPagoId,
      usuarioId,
      corte.ID_Corte,
    );
    const row = await uno(
      env,
      `SELECT v.*, m.Nombre AS Metodo_Nombre
       FROM Venta v LEFT JOIN Metodo_Pago m ON m.ID_Metodo_Pago = v.ID_Metodo_Pago
       WHERE v.ID_Venta = ?`,
      info.meta.last_row_id,
    );
    return json(201, await mapVenta(env, row));
  }

  if (method === 'POST' && path === '/api/caja/cerrar') {
    const body = await readJson(request);
    const usuarioId = requireInt(body.usuarioId ?? 1, 'usuarioId', 1);
    const corte = await getOpenCorte(env);
    if (!corte) throw new HttpError(404, 'No hay un corte de caja abierto');
    const { totalVentas, totales } = await computeCorteTotales(env, corte.ID_Corte);
    const surtidos = await uno(
      env,
      'SELECT COALESCE(SUM(Total), 0) AS total FROM Surtido WHERE Fecha_Hora >= ?',
      corte.Fecha_Hora_Apertura,
    );
    const totalSurtidos = Number(surtidos?.total || 0);
    const efectivoEsperado = Number(corte.Fondo_Inicial || 0) + Number(totales.EFECTIVO || 0);
    const efectivoContado =
      body.efectivoContado === undefined || body.efectivoContado === null
        ? efectivoEsperado
        : requireNumber(body.efectivoContado, 'efectivoContado');
    const ahora = new Date().toISOString();
    await env.DB.batch([
      env.DB.prepare(
        `UPDATE Corte_Caja
         SET Estado = 'CERRADO',
             Fecha_Hora_Cierre = ?,
             Total_Ventas = ?,
             Total_Surtidos = ?,
             Saldo = ?,
             Efectivo_Contado = ?
         WHERE ID_Corte = ?`,
      ).bind(ahora, totalVentas, totalSurtidos, totalVentas - totalSurtidos, efectivoContado, corte.ID_Corte),
      env.DB.prepare(
        `INSERT INTO Corte_Caja
           (ID_Usuario, Fecha, Fecha_Hora_Apertura, Fondo_Inicial, Estado)
         VALUES (?, ?, ?, ?, 'ABIERTO')`,
      ).bind(usuarioId, fechaLocal(), ahora, Number(corte.Fondo_Inicial || 0)),
    ]);
    const actualizado = await uno(env, 'SELECT * FROM Corte_Caja WHERE ID_Corte = ?', corte.ID_Corte);
    return json(200, { ...(await mapCorte(env, actualizado)), usuarioId });
  }

  // Historial de cortes
  if (method === 'GET' && path === '/api/cortes') {
    const solicitado = Number(url.searchParams.get('limite') || 60);
    const limite = Number.isFinite(solicitado)
      ? Math.min(Math.max(Math.trunc(solicitado), 1), 100)
      : 60;
    return json(200, await listarCortes(env, limite));
  }

  const corteMatch = path.match(/^\/api\/cortes\/(\d+)$/);
  if (method === 'GET' && corteMatch) {
    return json(200, await detalleCorte(env, Number(corteMatch[1])));
  }

  // Reportes
  if (method === 'GET' && path === '/api/reportes') {
    const meses = {
      ENERO: '01', FEBRERO: '02', MARZO: '03', ABRIL: '04', MAYO: '05', JUNIO: '06',
      JULIO: '07', AGOSTO: '08', SEPTIEMBRE: '09', OCTUBRE: '10', NOVIEMBRE: '11', DICIEMBRE: '12',
    };
    const periodo = normalizar(url.searchParams.get('periodo') || '');
    const mes = meses[periodo];
    if (!mes) throw new HttpError(400, 'Periodo inválido');
    const anio = String(url.searchParams.get('anio') || new Date().getFullYear());
    const ventas = await varios(
      env,
      `SELECT * FROM Venta
       WHERE strftime('%m', Fecha_Hora, '${OFFSET_SQL}') = ?
         AND strftime('%Y', Fecha_Hora, '${OFFSET_SQL}') = ?`,
      mes,
      anio,
    );
    const totalVentas = ventas.reduce((suma, venta) => suma + Number(venta.Total || 0), 0);
    const surtidos = await varios(
      env,
      `SELECT * FROM Surtido
       WHERE strftime('%m', Fecha_Hora, '${OFFSET_SQL}') = ?
         AND strftime('%Y', Fecha_Hora, '${OFFSET_SQL}') = ?`,
      mes,
      anio,
    );
    const totalSurtidos = surtidos.reduce((suma, surtido) => suma + Number(surtido.Total || 0), 0);
    const topProductos = await varios(
      env,
      `SELECT p.Nombre AS nombre, SUM(dv.Cantidad) AS piezas, SUM(dv.Cantidad * dv.Precio_Unitario) AS importe
       FROM Detalle_Venta dv
       JOIN Venta v ON v.ID_Venta = dv.ID_Venta
       JOIN Producto p ON p.ID_Producto = dv.ID_Producto
       WHERE strftime('%m', v.Fecha_Hora, '${OFFSET_SQL}') = ?
         AND strftime('%Y', v.Fecha_Hora, '${OFFSET_SQL}') = ?
       GROUP BY p.ID_Producto
       ORDER BY piezas DESC
       LIMIT 5`,
      mes,
      anio,
    );
    return json(200, {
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
}

export default {
  async fetch(request, env) {
    try {
      return await manejar(request, env);
    } catch (error) {
      const status = error instanceof HttpError ? error.status : 500;
      if (status >= 500) console.error(error);
      return json(status, { error: error.message || 'Error interno del servidor' });
    }
  },
};
