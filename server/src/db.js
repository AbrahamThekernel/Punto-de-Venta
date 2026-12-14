import { DatabaseSync } from 'node:sqlite';
import { randomBytes, scryptSync, timingSafeEqual } from 'node:crypto';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const dbPath = process.env.DB_PATH || join(__dirname, '..', 'punto_venta.db');

/** Modo demostración pública: no siembra las cuentas admin/super/user. */
export const demoMode = /^(1|true|yes|si|sí)$/i.test(String(process.env.DEMO_MODE || ''));
const demoPassword = process.env.DEMO_PASSWORD || 'demo123';

export const db = new DatabaseSync(dbPath);

db.exec('PRAGMA foreign_keys = ON;');
db.exec('PRAGMA journal_mode = WAL;');

db.exec(`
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

CREATE INDEX IF NOT EXISTS idx_venta_fecha ON Venta(Fecha_Hora);
CREATE INDEX IF NOT EXISTS idx_venta_corte ON Venta(ID_Corte);
CREATE INDEX IF NOT EXISTS idx_surtido_fecha ON Surtido(Fecha_Hora);
CREATE INDEX IF NOT EXISTS idx_baja_producto ON Baja_Producto(ID_Producto);
`);

// Migraciones para bases de datos creadas con versiones anteriores.
const columnasVenta = db.prepare('PRAGMA table_info(Venta)').all().map((c) => c.name);
if (!columnasVenta.includes('Concepto')) {
  db.exec("ALTER TABLE Venta ADD COLUMN Concepto TEXT NOT NULL DEFAULT 'VENTA'");
}
if (!columnasVenta.includes('ID_Venta_Origen')) {
  db.exec('ALTER TABLE Venta ADD COLUMN ID_Venta_Origen INTEGER');
}
if (!columnasVenta.includes('Motivo')) {
  db.exec('ALTER TABLE Venta ADD COLUMN Motivo TEXT');
}
db.exec('CREATE INDEX IF NOT EXISTS idx_venta_origen ON Venta(ID_Venta_Origen)');

/** Genera un hash scrypt con sal aleatoria: "sal:hash". */
export function hashPassword(password) {
  const salt = randomBytes(16).toString('hex');
  const hash = scryptSync(password, salt, 64).toString('hex');
  return `${salt}:${hash}`;
}

/** Compara una contraseña con el hash guardado en la base de datos. */
export function verifyPassword(password, stored) {
  const [salt, hash] = String(stored || '').split(':');
  if (!salt || !hash) return false;
  const candidate = scryptSync(password, salt, 64);
  const expected = Buffer.from(hash, 'hex');
  if (candidate.length !== expected.length) return false;
  return timingSafeEqual(candidate, expected);
}

/** Ejecuta una función dentro de una transacción. */
export function transaction(fn) {
  db.exec('BEGIN');
  try {
    const result = fn();
    db.exec('COMMIT');
    return result;
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  }
}

const metodos = ['EFECTIVO', 'TARJETA', 'CARTERA DIGITAL', 'TRANSFERENCIA'];

const proveedoresSemilla = [
  'MARLBORO',
  'BONAFONT',
  'COCA COLA',
  'GALLO',
  'SKWINKLES',
  'BIMBO',
];

const productosSemilla = [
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

// Usuarios simulados (datos de ejemplo para pruebas; nada de información personal real).
const usuariosSimulados = [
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

/** Inserta los catálogos iniciales solo la primera vez que se crea la BD. */
export function seedDatabase() {
  const usuarios = db.prepare('SELECT COUNT(*) AS total FROM Usuario').get().total;
  const insertUsuario = db.prepare(
    'INSERT OR IGNORE INTO Usuario (Nombre_Usuario, Contrasena, Nombre_Completo, Rol) VALUES (?, ?, ?, ?)',
  );
  const crearCuentaDemo = db.prepare(
    `INSERT INTO Usuario (Nombre_Usuario, Contrasena, Nombre_Completo, Rol)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(Nombre_Usuario) DO UPDATE SET Contrasena = excluded.Contrasena`,
  );

  if (usuarios === 0) {
    if (demoMode) {
      // Cuentas de la demo pública: sin acceso a la administración de usuarios.
      crearCuentaDemo.run(
        'demo',
        hashPassword(demoPassword),
        'Cuenta de demostración',
        'ADMINISTRADOR',
      );
      crearCuentaDemo.run(
        'demo.caja',
        hashPassword(demoPassword),
        'Caja de demostración',
        'USUARIO',
      );
    } else {
      insertUsuario.run('admin', hashPassword('admin'), 'Administrador del sistema', 'ADMINISTRADOR');
      insertUsuario.run('super', hashPassword('super'), 'Superusuario del sistema', 'SUPERUSUARIO');
      insertUsuario.run('user', hashPassword('user'), 'Usuario de mostrador', 'USUARIO');
    }
  }

  if (!demoMode) {
    // Usuarios simulados (datos de ejemplo, sin información personal real).
    // Se insertan con INSERT OR IGNORE para no duplicarlos en cada arranque.
    for (const u of usuariosSimulados) {
      insertUsuario.run(u.usuario, hashPassword(u.contrasena), u.nombreCompleto, u.rol);
    }
  } else if (usuarios > 0) {
    // Volumen creado antes en modo normal: invalida las cuentas con contraseña
    // conocida para que no queden accesibles en la demo pública y refresca la
    // contraseña de las cuentas demo si cambió DEMO_PASSWORD.
    db.prepare(
      `UPDATE Usuario SET Contrasena = ?
       WHERE Nombre_Usuario IN ('admin', 'super', 'user', 'simulado.caja', 'simulado.admin', 'simulado.super')`,
    ).run(hashPassword(randomBytes(32).toString('hex')));
    crearCuentaDemo.run(
      'demo',
      hashPassword(demoPassword),
      'Cuenta de demostración',
      'ADMINISTRADOR',
    );
    crearCuentaDemo.run(
      'demo.caja',
      hashPassword(demoPassword),
      'Caja de demostración',
      'USUARIO',
    );
  }

  const metodosCount = db.prepare('SELECT COUNT(*) AS total FROM Metodo_Pago').get().total;
  if (metodosCount === 0) {
    const insertMetodo = db.prepare('INSERT INTO Metodo_Pago (Nombre) VALUES (?)');
    for (const nombre of metodos) insertMetodo.run(nombre);
  }

  const proveedoresCount = db.prepare('SELECT COUNT(*) AS total FROM Proveedor').get().total;
  if (proveedoresCount === 0) {
    const insertProveedor = db.prepare('INSERT INTO Proveedor (Nombre) VALUES (?)');
    for (const nombre of proveedoresSemilla) insertProveedor.run(nombre);
  }

  const productosCount = db.prepare('SELECT COUNT(*) AS total FROM Producto').get().total;
  if (productosCount === 0) {
    const insertProducto = db.prepare(`
      INSERT INTO Producto
        (ID_Proveedor, Nombre, Descripcion, Precio_Venta, Existencia, Stock_Minimo, Stock_Maximo, Activo)
      VALUES (?, ?, ?, ?, ?, ?, ?, 1)
    `);
    const buscarProveedor = db.prepare('SELECT ID_Proveedor FROM Proveedor WHERE Nombre = ?');
    for (const p of productosSemilla) {
      const proveedor = buscarProveedor.get(p.proveedor);
      insertProducto.run(
        proveedor ? proveedor.ID_Proveedor : null,
        p.nombre,
        p.descripcion,
        p.precio,
        p.cantidad,
        p.stockMinimo,
        p.stockMaximo,
      );
    }
  }
}

seedDatabase();
