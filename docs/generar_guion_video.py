# -*- coding: utf-8 -*-
"""Guion para el video de explicación del código de la versión 1.2.0.

Genera `Guion-Video-Mejoras.docx`. El PDF se obtiene con Word.
"""
from pathlib import Path

from docx import Document
from docx.enum.table import WD_ALIGN_VERTICAL, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

BASE = Path(__file__).resolve().parent
DOCX = BASE / "Guion-Video-Mejoras.docx"

NAVY = RGBColor(0x0B, 0x25, 0x45)
BLUE = RGBColor(0x00, 0x77, 0xB6)
GRAY = RGBColor(0x5C, 0x6B, 0x7A)
DARK = RGBColor(0x1B, 0x26, 0x3B)
GREEN = RGBColor(0x1B, 0x7F, 0x4B)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
FONT = "Arial"
MONO = "Consolas"


def shade(cell, color):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), color)
    tcPr.append(shd)


def border_par(par, color, size, side="bottom"):
    pPr = par._p.get_or_add_pPr()
    pBdr = pPr.find(qn("w:pBdr"))
    if pBdr is None:
        pBdr = OxmlElement("w:pBdr")
        pPr.append(pBdr)
    el = OxmlElement(f"w:{side}")
    el.set(qn("w:val"), "single")
    el.set(qn("w:sz"), str(size))
    el.set(qn("w:space"), "4")
    el.set(qn("w:color"), color)
    pBdr.append(el)


def table_borders(table, color="CFDCE6", size=4):
    borders = OxmlElement("w:tblBorders")
    for edge in ("top", "left", "bottom", "right", "insideH", "insideV"):
        el = OxmlElement(f"w:{edge}")
        el.set(qn("w:val"), "single")
        el.set(qn("w:sz"), str(size))
        el.set(qn("w:space"), "0")
        el.set(qn("w:color"), color)
        borders.append(el)
    table._tbl.tblPr.append(borders)


def cell_margins(table, top=30, bottom=30, left=80, right=80):
    mar = OxmlElement("w:tblCellMar")
    for side, val in (("top", top), ("left", left), ("bottom", bottom), ("right", right)):
        el = OxmlElement(f"w:{side}")
        el.set(qn("w:w"), str(val))
        el.set(qn("w:type"), "dxa")
        mar.append(el)
    table._tbl.tblPr.append(mar)


def repeat_header(row):
    trPr = row._tr.get_or_add_trPr()
    el = OxmlElement("w:tblHeader")
    el.set(qn("w:val"), "true")
    trPr.append(el)


def no_split(row):
    trPr = row._tr.get_or_add_trPr()
    el = OxmlElement("w:cantSplit")
    el.set(qn("w:val"), "true")
    trPr.append(el)


def set_widths(table, widths):
    table.autofit = False
    tblW = table._tbl.tblPr.find(qn("w:tblW"))
    if tblW is None:
        tblW = OxmlElement("w:tblW")
        table._tbl.tblPr.insert(0, tblW)
    tblW.set(qn("w:type"), "dxa")
    tblW.set(qn("w:w"), str(int(Cm(sum(widths)).twips)))
    for gc, w in zip(table._tbl.tblGrid.findall(qn("w:gridCol")), widths):
        gc.set(qn("w:w"), str(int(Cm(w).twips)))
    for row in table.rows:
        for i, w in enumerate(widths):
            row.cells[i].width = Cm(w)


def field(par, instr):
    r1 = par.add_run()
    b = OxmlElement("w:fldChar")
    b.set(qn("w:fldCharType"), "begin")
    r1._r.append(b)
    r2 = par.add_run()
    it = OxmlElement("w:instrText")
    it.set(qn("xml:space"), "preserve")
    it.text = f" {instr} "
    r2._r.append(it)
    r3 = par.add_run()
    s = OxmlElement("w:fldChar")
    s.set(qn("w:fldCharType"), "separate")
    r3._r.append(s)
    r4 = par.add_run("1")
    r5 = par.add_run()
    e = OxmlElement("w:fldChar")
    e.set(qn("w:fldCharType"), "end")
    r5._r.append(e)
    for r in (r1, r2, r3, r4, r5):
        r.font.size = Pt(7.5)
        r.font.name = FONT
        r.font.color.rgb = GRAY


def rich(par, text, size=9.2, bold=False, color=DARK):
    """Escribe texto con **negritas** y `código` en línea."""
    import re

    for tok in re.split(r"(\*\*.+?\*\*|`.+?`)", text):
        if not tok:
            continue
        b = bold
        mono = False
        if tok.startswith("**") and tok.endswith("**"):
            tok, b = tok[2:-2], True
        elif tok.startswith("`") and tok.endswith("`"):
            tok, mono = tok[1:-1], True
        r = par.add_run(tok)
        r.font.name = MONO if mono else FONT
        r.font.size = Pt(size - 0.4 if mono else size)
        r.font.bold = b
        r.font.color.rgb = color


def para(text="", size=9.2, bold=False, color=DARK, align=None, before=0, after=4, line=1.1, keep=False):
    p = doc.add_paragraph()
    rich(p, text, size, bold, color)
    pf = p.paragraph_format
    pf.space_before = Pt(before)
    pf.space_after = Pt(after)
    pf.line_spacing = line
    pf.keep_with_next = keep
    if align is not None:
        p.alignment = align
    return p


def heading(text, size=11.5, before=10, after=4, page_break=False):
    p = doc.add_paragraph()
    r = p.add_run(text)
    r.font.name = FONT
    r.font.size = Pt(size)
    r.font.bold = True
    r.font.color.rgb = NAVY
    pf = p.paragraph_format
    pf.space_before = Pt(before)
    pf.space_after = Pt(after)
    pf.keep_with_next = True
    pf.page_break_before = page_break
    border_par(p, "48CAE4", 8, "bottom")
    return p


def bullet(text, size=9.2, color=DARK):
    p = doc.add_paragraph(style="List Bullet")
    rich(p, text, size, color=color)
    pf = p.paragraph_format
    pf.space_before = Pt(0)
    pf.space_after = Pt(2)
    pf.line_spacing = 1.06
    pf.left_indent = Cm(0.5)
    pf.first_line_indent = Cm(-0.3)
    return p


def numbered(numero, text, size=9.2):
    p = doc.add_paragraph()
    r = p.add_run(f"{numero}. ")
    r.font.name = FONT
    r.font.size = Pt(size)
    r.font.bold = True
    r.font.color.rgb = BLUE
    rich(p, text, size)
    pf = p.paragraph_format
    pf.space_before = Pt(0)
    pf.space_after = Pt(2)
    pf.line_spacing = 1.06
    pf.left_indent = Cm(0.75)
    pf.first_line_indent = Cm(-0.55)
    return p


def callout(text, color="EAF4FB", border="0077B6"):
    p = doc.add_paragraph()
    rich(p, text, 9.0)
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), color)
    p._p.get_or_add_pPr().append(shd)
    border_par(p, border, 12, "left")
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after = Pt(6)
    p.paragraph_format.left_indent = Cm(0.15)
    return p


def codigo(texto, size=7.4):
    """Bloque de código con fondo claro y fuente monoespaciada."""
    p = doc.add_paragraph()
    lineas = texto.strip("\n").split("\n")
    for i, linea in enumerate(lineas):
        r = p.add_run(linea)
        r.font.name = MONO
        r.font.size = Pt(size)
        r.font.color.rgb = DARK
        if i < len(lineas) - 1:
            r.add_break()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), "F2F7FA")
    p._p.get_or_add_pPr().append(shd)
    border_par(p, "B9D6E8", 6, "left")
    pf = p.paragraph_format
    pf.space_before = Pt(3)
    pf.space_after = Pt(5)
    pf.line_spacing = 1.0
    pf.left_indent = Cm(0.25)
    pf.keep_together = True
    return p


def table(headers, rows, widths, font=8.0, align=None, first_col_bold=False):
    t = doc.add_table(rows=1, cols=len(headers))
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    table_borders(t)
    cell_margins(t)
    hdr = t.rows[0]
    repeat_header(hdr)
    for i, text in enumerate(headers):
        c = hdr.cells[i]
        c.text = ""
        p = c.paragraphs[0]
        r = p.add_run(text)
        r.font.name = FONT
        r.font.size = Pt(font)
        r.font.bold = True
        r.font.color.rgb = WHITE
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER if (align and i in align) else WD_ALIGN_PARAGRAPH.LEFT
        p.paragraph_format.space_before = Pt(0)
        p.paragraph_format.space_after = Pt(0)
        p.paragraph_format.line_spacing = 1.0
        c.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
        shade(c, "0B2545")
    for row_vals in rows:
        row = t.add_row()
        for i, val in enumerate(row_vals):
            c = row.cells[i]
            c.text = ""
            p = c.paragraphs[0]
            rich(p, str(val), size=font, bold=(first_col_bold and i == 0))
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER if (align and i in align) else WD_ALIGN_PARAGRAPH.LEFT
            p.paragraph_format.space_before = Pt(0)
            p.paragraph_format.space_after = Pt(0)
            p.paragraph_format.line_spacing = 1.0
            c.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
        no_split(row)
    set_widths(t, widths)
    for idx, row in enumerate(t.rows[1:], start=1):
        if idx % 2 == 0:
            for c in row.cells:
                shade(c, "F7FBFD")
    sp = doc.add_paragraph()
    sp.paragraph_format.line_spacing = Pt(3)
    sp.paragraph_format.space_after = Pt(0)
    return t


# ---------------------------------------------------------------------------
doc = Document()
normal = doc.styles["Normal"]
normal.font.name = FONT
normal.font.size = Pt(9.2)
normal.font.color.rgb = DARK
normal.element.rPr.rFonts.set(qn("w:eastAsia"), FONT)
normal.paragraph_format.space_after = Pt(4)
normal.paragraph_format.line_spacing = 1.1

sec = doc.sections[0]
sec.page_width = Cm(21.0)
sec.page_height = Cm(29.7)
sec.top_margin = Cm(1.7)
sec.bottom_margin = Cm(1.5)
sec.left_margin = Cm(1.7)
sec.right_margin = Cm(1.7)
sec.header_distance = Cm(0.8)
sec.footer_distance = Cm(0.8)

hp = sec.header.paragraphs[0]
hr = hp.add_run("UTNG · Desarrollo de Aplicaciones Móviles · Unidad II")
hr.font.name = FONT
hr.font.size = Pt(7.5)
hr.font.color.rgb = GRAY
hp.alignment = WD_ALIGN_PARAGRAPH.RIGHT

fp = sec.footer.paragraphs[0]
fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = fp.add_run("Punto de Venta · Guion del video · Página ")
r.font.name = FONT
r.font.size = Pt(7.5)
r.font.color.rgb = GRAY
field(fp, "PAGE")
r = fp.add_run(" de ")
r.font.name = FONT
r.font.size = Pt(7.5)
r.font.color.rgb = GRAY
field(fp, "NUMPAGES")

# ---------------------------------------------------------------------------
# Portada
# ---------------------------------------------------------------------------
para("UNIVERSIDAD TECNOLÓGICA DEL NORTE DE GUANAJUATO", 8.6, True, color=NAVY,
     align=WD_ALIGN_PARAGRAPH.CENTER, after=1, line=1.0)
para("Técnico Superior Universitario · Desarrollo de Aplicaciones Móviles", 7.8, color=GRAY,
     align=WD_ALIGN_PARAGRAPH.CENTER, after=8, line=1.0)
para("Guion del video: cómo funciona el código", 20, True, color=NAVY,
     align=WD_ALIGN_PARAGRAPH.CENTER, after=2, line=1.02)
para("Filtros y búsqueda · Reimpresión · Devoluciones y cancelaciones", 10.8,
     color=BLUE, align=WD_ALIGN_PARAGRAPH.CENTER, after=4)
para("Punto de Venta — Sistema de Gestión de Inventario · Versión 1.2.0+6 · 14/12/2026",
     8.8, color=GRAY, align=WD_ALIGN_PARAGRAPH.CENTER, after=10)

callout("**Cómo usar este guion.** Cada bloque trae el tiempo, lo que debe verse en pantalla, "
        "la narración sugerida y el fragmento de código que conviene señalar. No es necesario "
        "leerlo palabra por palabra: está escrito para decirlo con naturalidad frente a la "
        "cámara. La versión corta de 90 segundos está al final.")

heading("Ficha del video")
table(
    ["Dato", "Detalle"],
    [["Título", "Cómo funciona el módulo de ventas: filtros, reimpresión y devoluciones"],
     ["Duración objetivo", "10 a 11 minutos (versión completa). Incluye una versión corta de 90 segundos."],
     ["Público", "Docente y compañeros con conocimientos básicos de Flutter, HTTP y bases de datos."],
     ["Objetivo", "Explicar las decisiones de código más relevantes, no recorrer todos los archivos."],
     ["Versión mostrada", "1.2.0+6 · paquete `mx.utng.puntodeventa`"],
     ["Demo web", "https://punto-venta-web.punto-venta-api.workers.dev/"],
     ["API", "https://punto-venta.punto-venta-api.workers.dev/api"],
     ["Cuentas", "`demo` / `demo123` (administrador) y `demo.caja` / `demo123` (cajero)"]],
    [3.8, 13.7], font=8.2, first_col_bold=True,
)

heading("Mapa del código que se va a mostrar")
table(
    ["Capa", "Archivo", "Qué se explica"],
    [["Modelo y estado", "`lib/data/ventas_store.dart`", "Estados de venta, total neto, piezas disponibles y filtros."],
     ["Cliente HTTP", "`lib/services/api_service.dart`", "Cómo viajan los filtros y las acciones a la API."],
     ["API local", "`server/src/index.js`", "Filtros SQL, validaciones y movimientos negativos."],
     ["Base de datos", "`server/src/db.js`", "Migración de columnas e índice sin perder datos."],
     ["API pública", "`cloudflare/src/index.js`", "El mismo contrato sobre D1 con `env.DB.batch`."],
     ["Interfaz", "`lib/screens/ventas_screen.dart`", "Buscador con retardo, filtros, diálogos y acciones."],
     ["Ticket", "`lib/services/ticket_printer.dart`", "PDF de 80 mm reutilizado para reimprimir."],
     ["Pruebas", "`test/ventas_store_test.dart`, `test/ticket_printer_test.dart`", "Modelo, filtros y PDF verificables."]],
    [3.0, 6.4, 8.1], font=7.9, first_col_bold=True,
)

heading("Preparación antes de grabar")
bullet("Abre la app web con la cuenta `demo` y deja una venta de varios productos a la mano.")
bullet("Ten abiertos los archivos en este orden: `ventas_store.dart`, `api_service.dart`, `server/src/index.js`, `db.js` y `ventas_screen.dart`.")
bullet("Amplía la letra del editor a 16–18 pt y oculta la barra lateral para que el código se lea en el video.")
bullet("Prepara una terminal con `flutter test` y otra con la URL de la API; no las ejecutes hasta que toque.")
bullet("Graba la demo primero y el código después: así puedes cortar si la red falla sin perder la explicación.")
bullet("Cierra notificaciones y verifica que no aparezcan datos reales ni contraseñas en pantalla.")

# ---------------------------------------------------------------------------
# Guion escena por escena
# ---------------------------------------------------------------------------
heading("1. Guion escena por escena", page_break=True)

para("La columna **Narración** está escrita para leerse en primera persona. Los corchetes indican "
     "acciones o cambios de pantalla, no texto para decir.", after=4)

table(
    ["Tiempo", "Escena y pantalla", "Narración sugerida"],
    [["0:00–0:30", "Portada de la app y título del video.",
      "“En este video explico cómo quedó el módulo de ventas de Punto de Venta: filtros, reimpresión de tickets, devoluciones y cancelaciones. La idea es mostrar las decisiones de código que hacen que funcione y que no rompa lo que ya existía.”"],
     ["0:30–1:15", "Diagrama simple: Flutter → API → SQLite/D1.",
      "“La app está hecha en Flutter y no guarda datos localmente. Todo pasa por una API REST que tiene dos implementaciones: Node con SQLite para local y un Worker de Cloudflare con D1 para la demo pública. Las dos respetan el mismo contrato JSON, así que la app funciona igual en ambos lados.”"],
     ["1:15–2:00", "Demo: buscar una venta, filtrar y abrir una tarjeta.",
      "“Parto de la pantalla de ventas. Escribo un folio o un producto, el buscador espera a que termine de teclear y consulta la API. Puedo combinar periodo, medio de pago y estado. El resumen me dice cuánto se vendió, cuánto se devolvió y cuánto quedó neto.”"],
     ["2:00–2:45", "`ventas_store.dart`: `EstadoVenta`, `VentaConfirmada`, `totalNeto`.",
      "“En el modelo, una venta no se marca como cancelada con un booleano. El estado se deduce de los movimientos ligados a ella: completada, con devolución o cancelada. El total neto se calcula restando lo devuelto, y las piezas disponibles se obtienen por producto. Eso evita que la interfaz tenga que repetir esas reglas.”"],
     ["2:45–3:30", "`FiltroVentas`: rangos y `copyWith`; `VentasStore.aplicarFiltro`.",
      "“El filtro es un objeto inmutable. Los rangos rápidos se convierten en fechas de inicio y fin, y `copyWith` permite cambiar un solo criterio sin perder los demás. El store aplica el filtro, limpia la lista y vuelve a consultar la API.”"],
     ["3:30–4:15", "`api_service.dart`: `getVentas`, `devolverVenta`, `cancelarVenta`.",
      "“El cliente HTTP solo arma la query y el cuerpo. Los filtros viajan como parámetros y las acciones como POST. La app no conoce SQL ni tablas: recibe JSON y lo convierte en modelos.”"],
     ["4:15–5:00", "`server/src/index.js`: condiciones del `GET /api/ventas`.",
      "“Del lado del servidor, el listado parte de una condición fija: solo ventas, no movimientos negativos. A esa base se le agregan condiciones según lo que pida el usuario. El texto busca en folio, producto, usuario y medio de pago. El estado se resuelve con subconsultas sobre los movimientos de origen.”"],
     ["5:00–5:45", "`validarFecha` y validación de estado.",
      "“Dos detalles importantes: las fechas se validan contra el calendario real, no solo con una expresión regular, así que una fecha como 2026-13-99 responde 400. Y un estado desconocido también se rechaza. Es mejor fallar claro que devolver datos que no significan nada.”"],
     ["5:45–6:45", "Ruta `POST /api/ventas/:id/devolucion`.",
      "“La devolución recibe producto, cantidad y motivo. Primero verifica que la venta exista, que sea una venta y que no esté cancelada. Luego calcula cuánto queda disponible por producto. Si se piden más piezas de las que hay, responde 409 con la cantidad exacta. Si todo está bien, registra el movimiento dentro de una transacción.”"],
     ["6:45–7:30", "`registrarMovimientoVenta`: inserción negativa y stock.",
      "“La pieza clave es esta: en lugar de borrar o editar la venta original, se inserta una venta nueva con total negativo, concepto DEVOLUCION o CANCELACION, el folio de origen y el motivo. El detalle también va en negativo y el stock se suma. Así el historial y los cortes siguen siendo auditables.”"],
     ["7:30–8:15", "`db.js`: `ALTER TABLE` e índice; `computeCorteTotales`.",
      "“Para que una base anterior siga funcionando, al arrancar se revisan las columnas y se agregan con ALTER TABLE si faltan; después se crea el índice por venta de origen. En los totales del corte se suma el total de cada movimiento, por eso una devolución resta sola, y el conteo de pagos solo cuenta totales positivos.”"],
     ["8:15–8:45", "`cloudflare/src/index.js`: `registrarMovimientoVenta` con `env.DB.batch`.",
      "“El Worker hace lo mismo sobre D1, pero cambia la forma de agrupar: usa `env.DB.batch` para enviar la inserción del detalle y la actualización del stock juntas. El contrato de respuesta es idéntico al de Node.”"],
     ["8:45–9:30", "`ventas_screen.dart`: `_devolver`, diálogo y validación del motivo.",
      "“En la interfaz, el diálogo solo muestra los productos con piezas disponibles, limita los botones de cantidad y exige un motivo de al menos tres caracteres antes de llamar a la API. Si el servidor rechaza, el mensaje se muestra tal cual, sin inventar un estado de éxito.”"],
     ["9:30–10:00", "`ticket_printer.dart`: `generarPdf` y `printTicket`.",
      "“La reimpresión no crea una venta nueva. Se genera el mismo PDF de 80 milímetros con folio, fecha, medio, productos y total, y se abre el diálogo del sistema. `generarPdf` existe aparte para poder probar el archivo sin abrir una impresora.”"],
     ["10:00–10:30", "`flutter test`, `flutter analyze` y prueba de humo.",
      "“Cierro con las pruebas: el modelo valida estados, neto y piezas; el PDF se genera y empieza con la firma correcta; y la prueba de humo del Worker recorre venta, filtros, devolución, cancelación y errores. Con eso cierro: la funcionalidad está integrada y queda documentada.”"]],
    [1.8, 5.6, 10.1], font=7.6, align=[0],
)

# ---------------------------------------------------------------------------
# Bloques de código
# ---------------------------------------------------------------------------
heading("2. Bloques de código para señalar", page_break=True)

para("Los fragmentos están recortados para que se lean en pantalla. Al grabarlos, abre el archivo "
     "completo y señala la función; el texto de apoyo es lo que conviene decir mientras se ve.", after=4)

heading("2.1 El estado se deduce de los movimientos", 10.6, before=7)
para("Archivo: `lib/data/ventas_store.dart` · clases `EstadoVenta` y `VentaConfirmada`.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
enum EstadoVenta { completada, parcial, cancelada }

double get total => lineas.fold(
  0.0, (suma, linea) => suma + linea.subtotal);

double get totalNeto {
  final neto = total - devuelto;
  return neto < 0 ? 0 : neto;
}

int get piezasDisponibles => lineas.fold(
  0, (suma, linea) => suma + cantidadDisponible(linea));

bool get puedeDevolver => !cancelada && piezasDisponibles > 0;""")
para("**Qué decir:** “El estado no se guarda como un campo editable: se deduce de los movimientos. "
     "El total neto nunca baja de cero y las piezas disponibles se calculan por producto. La interfaz "
     "solo pregunta `puedeDevolver` o `puedeCancelar`.”", after=3)

heading("2.2 Un filtro inmutable y un store que consulta", 10.6, before=7)
para("Archivo: `lib/data/ventas_store.dart` · `FiltroVentas` y `VentasStore.aplicarFiltro`.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
DateTime get desdeCalculado => switch (rango) {
  RangoVentas.hoy => _hoy,
  RangoVentas.sieteDias => _hoy.subtract(
    const Duration(days: 6)),
  RangoVentas.mes => DateTime(_hoy.year, _hoy.month, 1),
  RangoVentas.todo => DateTime(2000, 1, 1),
  RangoVentas.personalizado =>
    _soloFecha(desde ?? _hoy),
};

Future<void> aplicarFiltro(FiltroVentas filtro) async {
  _filtro = filtro;
  _ventas.clear();
  await cargar(forzar: true);
}""")
para("**Qué decir:** “Los rangos rápidos se traducen a fechas; el filtro personalizado usa el selector "
     "de rango. Cuando cambia un criterio, el store limpia la lista y consulta de nuevo. La lista se "
     "ordena por fecha para que la más reciente quede al final de la vista.”", after=3)

heading("2.3 El cliente HTTP no conoce la base de datos", 10.6, before=7)
para("Archivo: `lib/services/api_service.dart` · `getVentas`, `devolverVenta`.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
final query = <String, String>{
  'fecha': ?fecha,
  if (fecha == null && desde != null) 'desde': desde,
  if (fecha == null && hasta != null) 'hasta': hasta,
  if (texto != null && texto.trim().isNotEmpty)
    'texto': texto.trim(),
  if (medio != null) 'medio': medio.trim(),
  if (estado != null) 'estado': estado.trim(),
};

await _request(
  'POST',
  '/ventas/$ventaId/devolucion',
  body: {
    'usuarioId': usuarioId,
    'motivo': motivo,
    'lineas': lineas,
  },
);""")
para("**Qué decir:** “Aquí no hay SQL. El cliente solo decide qué parámetros viajan y arma el cuerpo "
     "del POST. Eso permite cambiar de Node a Cloudflare sin tocar la app.”", after=3)

heading("2.4 El listado filtra sin mezclar devoluciones", 10.6, before=7)
para("Archivo: `server/src/index.js` · `GET /api/ventas`.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
const condiciones = [
  "COALESCE(v.Concepto, 'VENTA') = 'VENTA'",
];
const parametros = [];

if (fecha) {
  validarFecha(fecha, 'fecha');
  condiciones.push(
    "date(v.Fecha_Hora, 'localtime') = ?");
  parametros.push(fecha);
}

if (estado === 'CANCELADA') {
  condiciones.push(`
    EXISTS (
      SELECT 1 FROM Venta r
      WHERE r.ID_Venta_Origen = v.ID_Venta
        AND r.Concepto = 'CANCELACION'
    )`);
}""")
para("**Qué decir:** “La condición base excluye los movimientos negativos: el historial muestra ventas, "
     "no reembolsos como si fueran cobros. A partir de ahí se agregan condiciones y parámetros. El estado "
     "se consulta con EXISTS sobre la venta de origen, sin duplicar filas.”", after=3)

heading("2.5 Validar una fecha de verdad", 10.6, before=7)
para("Archivo: `server/src/index.js` · `validarFecha`.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
function validarFecha(valor, campo) {
  const texto = String(valor || '');
  if (!/^\\d{4}-\\d{2}-\\d{2}$/.test(texto)) {
    throw new HttpError(400,
      `El campo "${campo}" debe tener el formato AAAA-MM-DD`);
  }
  const [anio, mes, dia] = texto.split('-').map(Number);
  const fecha = new Date(Date.UTC(anio, mes - 1, dia));
  if (fecha.getUTCFullYear() !== anio ||
      fecha.getUTCMonth() !== mes - 1 ||
      fecha.getUTCDate() !== dia) {
    throw new HttpError(400,
      `El campo "${campo}" no es una fecha válida`);
  }
  return texto;
}""")
para("**Qué decir:** “La expresión regular sola aceptaría 2026-13-99. Por eso se construye la fecha en "
     "UTC y se compara hacia atrás: si el mes o el día cambiaron, la fecha no existía y se responde 400.”", after=3)

heading("2.6 Devolución: validar antes de escribir", 10.6, before=7)
para("Archivo: `server/src/index.js` · `POST /api/ventas/:id/devolucion`.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
const ventaOriginal = getVentaRow(ventaId);
if (!ventaOriginal)
  throw new HttpError(404, 'Venta no encontrada');
if ((ventaOriginal.Concepto || 'VENTA') !== 'VENTA')
  throw new HttpError(400, 'Solo se pueden devolver ventas');

const movimientos = movimientosDeVenta(ventaId);
if (movimientos.some(m => m.Concepto === 'CANCELACION'))
  throw new HttpError(409,
    'La venta está cancelada y ya no admite devoluciones');

const disponible = original.cantidad -
  Number(devueltos[productoId] || 0);
if (cantidad > disponible) {
  throw new HttpError(409,
    `Solo se pueden devolver ${disponible} pieza(s)`);
}""")
para("**Qué decir:** “El orden importa: primero existencia, luego tipo de movimiento, luego estado y al "
     "final cantidades. Cada error tiene su código: 404 si no existe, 400 si no es una venta, 409 si el "
     "estado o la cantidad no permiten la operación.”", after=3)

heading("2.7 La venta original no se toca", 10.6, before=7)
para("Archivo: `server/src/index.js` · `registrarMovimientoVenta`.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
const total = lineas.reduce((suma, linea) =>
  suma + linea.cantidad * linea.precioUnitario, 0);

const info = db.prepare(`
  INSERT INTO Venta
    (Fecha_Hora, Total, ID_Metodo_Pago, ID_Usuario,
     ID_Corte, Concepto, ID_Venta_Origen, Motivo)
  VALUES (?, ?, ?, ?, ?, ?, ?, ?)
`).run(
  new Date().toISOString(),
  -total,
  ventaOriginal.ID_Metodo_Pago,
  usuarioId,
  corte.ID_Corte,
  concepto,
  ventaOriginal.ID_Venta,
  motivo,
);

// El detalle va negativo y el stock se suma.
insertDetalle.run(ventaId, linea.productoId,
  -linea.cantidad, linea.precioUnitario);
sumarStock.run(linea.cantidad, linea.productoId);""")
para("**Qué decir:** “Esta es la decisión central del diseño. No se edita ni se borra la venta: se crea "
     "un movimiento negativo ligado por `ID_Venta_Origen`. El detalle también es negativo para que los "
     "reportes y el corte resten solos. El stock se devuelve en la misma transacción.”", after=3)

heading("2.8 El corte suma solo, sin reescribir el pasado", 10.6, before=7)
para("Archivo: `server/src/index.js` · `computeCorteTotales` y `server/src/db.js`.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
// Migración para bases que ya existían
if (!columnasVenta.includes('ID_Venta_Origen')) {
  db.exec('ALTER TABLE Venta ADD COLUMN ID_Venta_Origen INTEGER');
}
if (!columnasVenta.includes('Motivo')) {
  db.exec('ALTER TABLE Venta ADD COLUMN Motivo TEXT');
}
db.exec(`CREATE INDEX IF NOT EXISTS idx_venta_origen
  ON Venta(ID_Venta_Origen)`);

// En el corte, una devolución resta sola
SELECT ID_Metodo_Pago,
       SUM(CASE WHEN Total > 0 THEN 1 ELSE 0 END) AS num,
       COALESCE(SUM(Total), 0) AS total
FROM Venta
WHERE ID_Corte = ?
GROUP BY ID_Metodo_Pago""")
para("**Qué decir:** “La migración es idempotente: revisa las columnas y las agrega solo si faltan. El "
     "índice acelera las consultas por venta de origen. En el corte no hay una resta especial: el total "
     "negativo ya resta, y el conteo solo cuenta totales positivos para no inflar el número de pagos.”", after=3)

heading("2.9 El mismo contrato en Cloudflare D1", 10.6, before=7)
para("Archivo: `cloudflare/src/index.js` · `registrarMovimientoVenta` y ruta de devolución.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
const info = await ejecutar(env, `
  INSERT INTO Venta
    (Fecha_Hora, Total, ID_Metodo_Pago, ID_Usuario,
     ID_Corte, Concepto, ID_Venta_Origen, Motivo)
  VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
  new Date().toISOString(), -total,
  ventaOriginal.ID_Metodo_Pago, usuarioId,
  corte.ID_Corte, concepto,
  ventaOriginal.ID_Venta, motivo);

const sentencias = lineas.flatMap((linea) => [
  env.DB.prepare(`INSERT INTO Detalle_Venta ...`)
    .bind(ventaId, linea.productoId,
      -linea.cantidad, linea.precioUnitario),
  env.DB.prepare(`UPDATE Producto
    SET Existencia = Existencia + ?
    WHERE ID_Producto = ?`)
    .bind(linea.cantidad, linea.productoId),
]);

await env.DB.batch(sentencias);""")
para("**Qué decir:** “En D1 no hay transacciones interactivas como en SQLite, así que se usa un batch: "
     "las sentencias de detalle y stock se envían juntas. La lógica y la respuesta JSON son las mismas "
     "que en Node.”", after=3)

heading("2.10 La interfaz valida antes de llamar", 10.6, before=7)
para("Archivo: `lib/screens/ventas_screen.dart` · `_devolver`, `_DevolucionDialog` y buscador.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
void _buscarConRetardo(String _) {
  setState(() {});
  _debounce?.cancel();
  _debounce = Timer(
    const Duration(milliseconds: 450), () => _aplicar());
}

if (_motivo.text.trim().length < 3) {
  setState(() => _error =
    'Escribe un motivo de al menos 3 caracteres.');
  return;
}

final ok = await VentasStore.instance.devolverVenta(
  ventaId: venta.folio,
  motivo: resultado.motivo,
  cantidades: resultado.cantidades,
);""")
para("**Qué decir:** “El buscador espera 450 milisegundos para no lanzar una petición por cada tecla. "
     "El diálogo solo deja elegir hasta las piezas disponibles y exige motivo. Si la API falla, se muestra "
     "el mensaje del servidor; no se simula un éxito local.”", after=3)

heading("2.11 Reimprimir es generar el mismo PDF", 10.6, before=7)
para("Archivo: `lib/services/ticket_printer.dart` · `generarPdf` y `printTicket`.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
static Future<Uint8List> generarPdf(TicketData data) {
  return _construir(data).save();
}

static Future<void> printTicket(TicketData data) async {
  final doc = _construir(data);
  final pageFormat = _formato();
  await Printing.layoutPdf(
    name: 'ticket.pdf',
    format: pageFormat,
    onLayout: (_) async => doc.save(),
  );
}""")
para("**Qué decir:** “La reimpresión reutiliza el generador del ticket original. No crea una venta ni "
     "mueve inventario. `generarPdf` se separó para probar el archivo en `flutter test` sin abrir el "
     "diálogo del sistema.”", after=3)

heading("2.12 Pruebas que respaldan la explicación", 10.6, before=7)
para("Archivos: `test/ventas_store_test.dart` y `test/ticket_printer_test.dart`.", size=8.2, color=GRAY, after=2, keep=True)
codigo("""
expect(venta.total, 75);
expect(venta.totalNeto, 45);
expect(venta.cantidadDevuelta(2), 2);
expect(venta.piezasDisponibles, 3);
expect(venta.puedeDevolver, isTrue);

final bytes = await TicketPrinter.generarPdf(ticket);
expect(bytes.length, greaterThan(1000));
expect(String.fromCharCodes(bytes.take(5)), '%PDF-');""")
para("**Qué decir:** “Las pruebas no dependen de la red: construyen el modelo desde JSON y verifican los "
     "cálculos; para el ticket revisan que el PDF exista y tenga la firma correcta. La prueba de humo del "
     "Worker cubre el flujo completo contra D1.”", after=3)

# ---------------------------------------------------------------------------
# Versión corta
# ---------------------------------------------------------------------------
heading("3. Versión corta de 90 segundos", page_break=True)
para("Ideal para una exposición rápida o para redes. Mantiene la demo y solo tres ideas de código.", after=4)

table(
    ["Tiempo", "Qué se ve", "Qué se dice"],
    [["0:00–0:10", "Logo y pantalla de ventas.", "“Este es el módulo de ventas de Punto de Venta: ahora permite buscar, reimprimir y devolver.”"],
     ["0:10–0:35", "Buscar un folio y filtrar por efectivo.", "“El buscador consulta la API con un retardo de 450 ms y combina periodo, medio de pago y estado. El resumen muestra vendido, devuelto y neto.”"],
     ["0:35–1:00", "Abrir una venta y devolver una pieza.", "“La devolución no borra la venta: inserta un movimiento negativo ligado a la original, con motivo, y regresa el stock. El corte abierto refleja el reembolso; los cerrados no se tocan.”"],
     ["1:00–1:20", "Mostrar `registrarMovimientoVenta`.", "“Esta es la pieza clave: total negativo, detalle negativo y stock sumado en la misma transacción. La venta original queda intacta y todo es auditable.”"],
     ["1:20–1:30", "`flutter test` y cierre.", "“Con pruebas de modelo, PDF y una prueba de humo del Worker, la funcionalidad queda integrada sin romper lo anterior.”"]],
    [1.8, 5.4, 10.3], font=8.0, align=[0],
)

heading("4. Lista de comprobación al terminar de grabar")
bullet("Se entiende que la app no guarda datos y que hay dos backends con el mismo contrato.")
bullet("Se mostró al menos una búsqueda, una reimpresión y una devolución reales.")
bullet("Se explicó por qué se usa un movimiento negativo en lugar de editar la venta.")
bullet("Se mencionó la migración automática y que los cortes cerrados no se modifican.")
bullet("Se mostraron las pruebas y el comando `flutter analyze` sin errores.")
bullet("No aparecen contraseñas, tokens, correos ni datos personales en pantalla.")
bullet("El audio es claro, el código se lee y el video cierra con la URL de la demo.")

callout("**Cierre sugerido.** “La mejora no cambió la navegación que el usuario ya conocía: agregó "
        "búsqueda, reimpresión y correcciones auditables sobre la misma pantalla. La app, la API local y "
        "el Worker comparten el mismo contrato, y las pruebas cubren los cálculos, el PDF y los errores "
        "principales. Eso es lo que hace que la funcionalidad sea confiable y no solo una pantalla nueva.”",
        color="EAF7EF", border="1B7F4B")

doc.core_properties.title = "Guion del video — Mejoras del módulo de ventas"
doc.core_properties.subject = "Explicación del código de filtros, reimpresión, devoluciones y cancelaciones"
doc.core_properties.author = "UTNG"
doc.core_properties.comments = "Guion para video de 10 minutos con versión corta de 90 segundos."

doc.save(DOCX)
print("DOCX generado:", DOCX)
