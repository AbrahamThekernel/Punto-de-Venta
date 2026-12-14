-- Esquema de la base D1 del punto de venta.
-- El Worker también lo aplica solo (CREATE IF NOT EXISTS) en la primera petición,
-- así que este archivo es opcional. Sirve para inspeccionar o recrear la base:
--   npx wrangler d1 execute punto-venta-db --remote --file=schema.sql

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
CREATE INDEX IF NOT EXISTS idx_venta_origen ON Venta(ID_Venta_Origen);
CREATE INDEX IF NOT EXISTS idx_surtido_fecha ON Surtido(Fecha_Hora);
CREATE INDEX IF NOT EXISTS idx_baja_producto ON Baja_Producto(ID_Producto);
