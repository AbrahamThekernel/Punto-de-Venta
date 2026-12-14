# -*- coding: utf-8 -*-
"""Documento de la mejora: filtros, reimpresión, devoluciones y cancelaciones.

Responde las tres preguntas de la rúbrica:
1. Necesidad y diseño/flujo.
2. Integración sin afectar funciones existentes.
3. Al menos tres escenarios de prueba, incluido un caso de error.

Genera `Punto-de-Venta-Mejoras-Ventas.docx`; el PDF se obtiene con Word.
"""
from pathlib import Path
import re

from docx import Document
from docx.enum.table import WD_ALIGN_VERTICAL, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

BASE = Path(__file__).resolve().parent
DOCX = BASE / "Punto-de-Venta-Mejoras-Ventas.docx"

NAVY = RGBColor(0x0B, 0x25, 0x45)
BLUE = RGBColor(0x00, 0x77, 0xB6)
GRAY = RGBColor(0x5C, 0x6B, 0x7A)
DARK = RGBColor(0x1B, 0x26, 0x3B)
GREEN = RGBColor(0x1B, 0x7F, 0x4B)
CORAL = RGBColor(0xC0, 0x39, 0x2B)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
FONT = "Arial"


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


def cell_margins(table, top=25, bottom=25, left=70, right=70):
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
        r.font.name = "Consolas" if mono else FONT
        r.font.size = Pt(size - 0.5 if mono else size)
        r.font.bold = b
        r.font.color.rgb = color


def para(text="", size=9.2, bold=False, color=DARK, align=None, before=0, after=4, line=1.1):
    p = doc.add_paragraph()
    rich(p, text, size, bold, color)
    pf = p.paragraph_format
    pf.space_before = Pt(before)
    pf.space_after = Pt(after)
    pf.line_spacing = line
    if align is not None:
        p.alignment = align
    return p


def heading(text, size=11.5, before=10, after=4):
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
    shade_par = OxmlElement("w:shd")
    shade_par.set(qn("w:val"), "clear")
    shade_par.set(qn("w:color"), "auto")
    shade_par.set(qn("w:fill"), color)
    p._p.get_or_add_pPr().append(shade_par)
    border_par(p, border, 12, "left")
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after = Pt(6)
    p.paragraph_format.left_indent = Cm(0.15)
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
r = fp.add_run("Punto de Venta · Mejoras del módulo de ventas · Página ")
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
para("Mejoras del módulo de ventas", 20, True, color=NAVY,
     align=WD_ALIGN_PARAGRAPH.CENTER, after=2, line=1.02)
para("Filtros y búsqueda · Reimpresión de tickets · Devoluciones y cancelaciones", 11,
     color=BLUE, align=WD_ALIGN_PARAGRAPH.CENTER, after=4)
para("Punto de Venta — Sistema de Gestión de Inventario · Base 1.2.0+6 · 13/12/2026",
     8.8, color=GRAY, align=WD_ALIGN_PARAGRAPH.CENTER, after=12)

callout("**Propósito del documento.** Responder las tres preguntas de la rúbrica sobre la "
        "nueva funcionalidad: (1) necesidad y diseño/flujo, (2) integración sin afectar "
        "lo existente y (3) al menos tres escenarios de prueba, incluido un caso de error.")

heading("Resumen de lo agregado")
table(
    ["Funcionalidad", "Qué resuelve", "Dónde se usa"],
    [["**Filtros y búsqueda de ventas**",
      "Encontrar una venta por folio, producto, usuario o medio de pago, y acotar por periodo, medio de pago y estado.",
      "MENÚ DE VENTAS y CORTES ANTERIORES"],
     ["**Reimpresión de ticket**",
      "Entregar una copia del comprobante sin volver a cobrar ni mover inventario.",
      "Venta expandida y detalle de un corte"],
     ["**Devoluciones parciales**",
      "Regresar solo las piezas que el cliente devuelve, indicando el motivo y devolviendo el stock.",
      "Venta expandida → DEVOLVER"],
     ["**Cancelaciones**",
      "Anular el saldo pendiente de una venta con un motivo; el reembolso queda en el corte abierto.",
      "Venta expandida → CANCELAR"]],
    [4.0, 9.6, 4.0], font=8.1, first_col_bold=False,
)

# ---------------------------------------------------------------------------
# Pregunta 1
# ---------------------------------------------------------------------------
heading("1. ¿La nueva funcionalidad responde a una necesidad y cuenta con diseño o flujo explicado?", 11.2)

para("**Sí.** Antes de la mejora, el menú de ventas solo mostraba las ventas del día en orden "
     "descendente y no permitía buscar, reimprimir ni corregir una operación. En una caja real "
     "esto obliga a revisar la lista completa, a repetir un cobro para entregar un comprobante "
     "o a modificar la base de datos para resolver un error. Las tres necesidades concretas son:", after=3)

bullet("**Localizar rápido una operación.** El cajero necesita responder “¿qué se vendió?”, "
       "“¿cuánto se cobró?” y “¿quién lo atendió?” sin recorrer todo el historial.")
bullet("**Entregar un comprobante sin cobrar dos veces.** La reimpresión reutiliza el ticket de "
       "80 mm ya existente y no crea una venta nueva.")
bullet("**Corregir errores sin romper la contabilidad.** Una devolución o cancelación debe "
       "regresar el stock, reflejar el reembolso en la caja y dejar rastro del motivo, sin "
       "alterar los cortes ya cerrados.")

para("**Diseño de la solución.** La mejora se apoya en la pantalla de ventas existente para no "
     "cambiar la navegación que el usuario ya conoce. El listado se convierte en un historial "
     "consultable y cada tarjeta conserva su detalle expandible.", before=4, after=3)

table(
    ["Elemento de diseño", "Comportamiento"],
    [["Buscador superior", "Consulta la API con un retardo de 450 ms. Acepta folio, nombre de producto, usuario o medio de pago."],
     ["Filtro de periodo", "Botones HOY, 7 DÍAS, ESTE MES, TODO y PERSONALIZADO (selector de rango de fechas)."],
     ["Filtro de medio de pago", "TODOS, EFECTIVO, TARJETA, CARTERA DIGITAL y TRANSFERENCIA."],
     ["Filtro de estado", "TODAS, COMPLETADA, CON DEVOLUCIÓN y CANCELADA."],
     ["Resumen del filtro", "Cantidad de ventas, total vendido, total devuelto/cancelado y neto cobrado."],
     ["Tarjeta de venta", "Folio, fecha, total, piezas, medio de pago, distintivo de estado y motivo cuando existe."],
     ["Acciones", "REIMPRIMIR, DEVOLVER (si quedan piezas) y CANCELAR (si no está cancelada)."]],
    [4.6, 12.9], font=8.1, first_col_bold=True, align=[0],
)

para("**Flujo principal de una devolución parcial**", before=6, after=2)
numbered(1, "El usuario entra a **MENÚ DE VENTAS** y localiza la venta con el buscador o los filtros.")
numbered(2, "Expande la tarjeta y pulsa **DEVOLVER**. El sistema muestra solo los productos con piezas disponibles.")
numbered(3, "Elige la cantidad con los botones − y +, escribe el **motivo** (mínimo 3 caracteres) y confirma.")
numbered(4, "La API valida que la cantidad no exceda lo vendido y que la venta no esté cancelada.")
numbered(5, "Se inserta un movimiento negativo `DEVOLUCION` ligado a la venta original, se devuelve el stock y se registra el reembolso en el corte abierto.")
numbered(6, "La tarjeta cambia a **CON DEVOLUCIÓN**, muestra el monto devuelto y el neto; la venta original permanece intacta.")

para("**Flujo de cancelación**", before=4, after=2)
numbered(1, "En la misma tarjeta se pulsa **CANCELAR**; el diálogo explica cuántas piezas regresarán y cuánto se reembolsará.")
numbered(2, "Se escribe el motivo y se confirma. La API calcula el saldo no devuelto y genera un movimiento `CANCELACION`.")
numbered(3, "Si la venta ya estaba cancelada o ya se había devuelto por completo, la operación se rechaza con un mensaje claro.")
numbered(4, "La tarjeta queda en **CANCELADA** y ya no ofrece devoluciones ni una segunda cancelación.")

para("**Reglas de negocio implementadas**", before=4, after=2)
bullet("Una devolución nunca puede superar las piezas vendidas menos las ya devueltas.")
bullet("Una venta cancelada no admite devoluciones ni otra cancelación.")
bullet("Una cancelación solo reembolsa el saldo pendiente; si hubo devoluciones previas, no las duplica.")
bullet("El reembolso se aplica al corte **abierto**; los cortes cerrados quedan inmutables como histórico.")
bullet("El stock regresa al inventario en la misma transacción que el movimiento negativo.")

para("**Modelo de datos.** Se agregaron dos columnas a `Venta` y se reutiliza `Detalle_Venta` con cantidades negativas:", before=4, after=3)
table(
    ["Campo", "Tipo", "Uso"],
    [["`ID_Venta_Origen`", "ENTERO", "Folio de la venta que se devuelve o cancela; queda nulo en ventas normales."],
     ["`Motivo`", "TEXTO", "Razón escrita por el usuario; se muestra en la tarjeta y en el detalle del corte."],
     ["`Concepto`", "TEXTO", "`VENTA`, `DEVOLUCION` o `CANCELACION`."],
     ["`Total`", "REAL", "Negativo en devoluciones y cancelaciones para que la caja y los reportes lo resten."],
     ["`Detalle_Venta.Cantidad`", "ENTERO", "Negativo en los movimientos, para distinguirlos del cobro original."]],
    [4.2, 2.2, 11.1], font=8.0, first_col_bold=False,
)

# ---------------------------------------------------------------------------
# Pregunta 2
# ---------------------------------------------------------------------------
heading("2. ¿La nueva funcionalidad está integrada y funciona sin afectar las funciones existentes?", 11.2)

para("**Sí.** La mejora se implementó en las dos variantes del backend —API local con Node y "
     "Worker de Cloudflare con D1— y en la app Flutter. Ambas APIs conservan el mismo contrato "
     "JSON, por lo que la app funciona igual en la demo pública y en un servidor local.", after=3)

table(
    ["Capa", "Cambio realizado", "Archivos principales"],
    [["Base de datos", "Columnas nuevas, índice por venta de origen y migración automática para bases ya creadas.", "`server/src/db.js`, `cloudflare/src/index.js`, `cloudflare/schema.sql`"],
     ["API local (Node)", "Filtros de ventas, consulta individual, devolución y cancelación transaccional.", "`server/src/index.js`"],
     ["API pública (Worker)", "Las mismas rutas y reglas sobre D1, con migración al primer arranque.", "`cloudflare/src/index.js`"],
     ["Cliente Flutter", "Métodos de consulta con filtros, devolución y cancelación.", "`lib/services/api_service.dart`"],
     ["Estado y modelos", "Estado de venta, piezas devueltas, filtros y totales netos.", "`lib/data/ventas_store.dart`"],
     ["Interfaz", "Buscador, filtros, reimpresión, diálogos de devolución/cancelación y búsqueda de cortes.", "`ventas_screen.dart`, `corte_detalle_screen.dart`, `cortes_screen.dart`"],
     ["Pruebas", "Modelos de venta/filtros y escenarios de humo del Worker.", "`test/ventas_store_test.dart`, `cloudflare/pruebas.mjs`"]],
    [3.1, 8.9, 5.5], font=7.9, first_col_bold=True,
)

para("**Compatibilidad y no regresión**", before=6, after=2)
bullet("`GET /api/ventas?fecha=AAAA-MM-DD` sigue funcionando; sin parámetros devuelve las ventas de hoy, igual que antes.")
bullet("El filtrado por defecto excluye los movimientos negativos, de modo que el listado de ventas no muestra reembolsos como si fueran cobros.")
bullet("Los totales de caja, cortes y reportes suman `Total`, por lo que un reembolso resta de forma natural sin cambiar las consultas existentes.")
bullet("Los conteos de pagos usan `Total > 0`, así una devolución no infla el número de ventas del corte.")
bullet("Los cortes cerrados no se editan: el reembolso se registra en el corte abierto y el histórico conserva la venta original y sus movimientos.")
bullet("La reimpresión reutiliza `TicketPrinter` y solo abre el diálogo del sistema; no crea ventas, pagos ni movimientos de inventario.")
bullet("Las bases existentes se migran al arrancar: si faltan `ID_Venta_Origen` o `Motivo`, se agregan con `ALTER TABLE` y luego se crea el índice.")

para("**Verificación ejecutada**", before=6, after=3)
table(
    ["Comprobación", "Comando / entorno", "Resultado"],
    [["Análisis estático de Flutter", "`flutter analyze`", "Sin observaciones."],
     ["Pruebas automatizadas", "`flutter test`", "11 pruebas aprobadas (cortes, ventas, filtros, reimpresión y widget de acceso)."],
     ["Prueba de humo del Worker + D1", "`node pruebas.mjs` en `cloudflare/`", "TODO CORRECTO: catálogo, venta, caja, cortes, filtros, devolución, cancelación y errores."],
     ["API local Node", "Pruebas manuales con venta, devolución y cancelación", "Estados y códigos HTTP esperados; stock restaurado."],
     ["Migración de base antigua", "Base con la tabla `Venta` sin columnas nuevas", "Se agregaron `ID_Venta_Origen` y `Motivo`, y el índice `idx_venta_origen`."],
     ["Compatibilidad del APK/web", "Mismo contrato en Node y Worker", "La app no requiere cambios de configuración."]],
    [4.6, 6.3, 6.6], font=7.9, first_col_bold=False,
)

# ---------------------------------------------------------------------------
# Pregunta 3
# ---------------------------------------------------------------------------
heading("3. ¿Se documentan al menos tres escenarios de prueba de la nueva funcionalidad, incluido un caso de error?", 11.2)

para("Se documentan siete escenarios: cuatro de operación normal y tres de error. Los resultados "
     "se obtuvieron con la prueba de humo del Worker y con las pruebas de modelo de Flutter; "
     "las comprobaciones de interfaz se hicieron sobre la app compilada.", after=3)

table(
    ["ID", "Escenario", "Pasos", "Resultado esperado", "Resultado obtenido"],
    [["CP-01", "**Búsqueda y filtros combinados**",
      "Registrar una venta; abrir MENÚ DE VENTAS; buscar su folio; filtrar por EFECTIVO y COMPLETADA.",
      "La venta aparece y el resumen muestra cantidad, total y neto.",
      "Aprobado: la búsqueda por folio y los filtros de medio/estado devolvieron la venta."],
     ["CP-02", "**Reimpresión de ticket**",
      "Expandir una venta; pulsar REIMPRIMIR; elegir impresora o guardar PDF.",
      "Se abre el ticket de 80 mm con folio, fecha, medio, productos y total, sin crear otra venta.",
      "Aprobado: se genera el PDF de reimpresión con folio, fecha, medio, productos y total."],
     ["CP-03", "**Devolución parcial exitosa**",
      "Vender 3 piezas; DEVOLVER 1 pieza con motivo; confirmar.",
      "Estado CON DEVOLUCIÓN, devuelto igual al precio de 1 pieza y stock +1.",
      "Aprobado: estado PARCIAL, devuelto 12.50 y stock restaurado."],
     ["CP-04", "**Cancelación total**",
      "Sobre la venta anterior, CANCELAR con motivo; confirmar.",
      "Estado CANCELADA, reembolso del saldo y stock de las piezas restantes.",
      "Aprobado: estado CANCELADA, devuelto total 37.50 y stock completo."],
     ["CP-05", "**Error: devolver más de lo vendido**",
      "En una venta de 3 piezas, intentar devolver 99.",
      "HTTP 409 con mensaje “Solo se pueden devolver 3 pieza(s)…”; no cambia el stock.",
      "Aprobado: 409 y mensaje con la cantidad disponible."],
     ["CP-06", "**Error: cancelar dos veces**",
      "Cancelar una venta y repetir la cancelación.",
      "HTTP 409 “La venta ya está cancelada”; no se duplica el reembolso.",
      "Aprobado: 409 y sin movimiento adicional."],
     ["CP-07", "**Error: fecha de filtro inválida**",
      "Consultar `GET /api/ventas?desde=2026-13-99`.",
      "HTTP 400 por fecha imposible, sin consultar la base.",
      "Aprobado: 400 con mensaje de fecha no válida."]],
    [1.1, 3.7, 4.7, 4.2, 3.8], font=7.3, align=[0],
)

para("**Casos de error adicionales cubiertos por el código**", before=5, after=2)
bullet("Devolver una venta cancelada responde HTTP 409 (“ya no admite devoluciones”).")
bullet("Cancelar una venta ya devuelta por completo responde HTTP 409 (“ya fue devuelta por completo”).")
bullet("Un motivo vacío o menor a 3 caracteres se rechaza antes de llamar a la API.")
bullet("Una venta inexistente responde HTTP 404.")

para("**Cómo reproducir las pruebas**", before=5, after=2)
para("# App Flutter\n"
     "flutter analyze\n"
     "flutter test\n\n"
     "# API local\n"
     "cd server && npm start\n\n"
     "# Worker + D1 en local\n"
     "cd cloudflare\n"
     ".\\node_modules\\.bin\\wrangler dev --local\n"
     "node pruebas.mjs", size=8.0, after=6)

callout("**Conclusión.** La mejora atiende una necesidad real de la operación de caja, tiene un "
        "flujo definido y reglas explícitas, se integró en la app y en las dos APIs sin romper "
        "los endpoints ni los cortes existentes, y cuenta con escenarios de prueba documentados "
        "que incluyen validaciones de error. Los tres criterios de la rúbrica quedan cubiertos.",
        color="EAF7EF", border="1B7F4B")

para("☑ La funcionalidad responde a una necesidad y tiene diseño/flujo explicado.", 9.4, True, GREEN, after=1)
para("☑ Está integrada y funciona sin afectar las funciones existentes.", 9.4, True, GREEN, after=1)
para("☑ Se documentan al menos tres escenarios de prueba, incluido un caso de error.", 9.4, True, GREEN, after=6)

doc.core_properties.title = "Punto de Venta — Mejoras del módulo de ventas"
doc.core_properties.subject = "Filtros, reimpresión, devoluciones y cancelaciones"
doc.core_properties.author = "UTNG"
doc.core_properties.comments = "Documento de respuesta a la rúbrica de la nueva funcionalidad."

doc.save(DOCX)
print("DOCX generado:", DOCX)
