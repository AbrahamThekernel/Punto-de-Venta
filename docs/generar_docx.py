# -*- coding: utf-8 -*-
"""Genera el DOCX del informe U4 (Punto de Venta) con python-docx."""
from pathlib import Path
import re

from docx import Document
from docx.enum.table import WD_ALIGN_VERTICAL, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_BREAK
from docx.enum.section import WD_SECTION
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

BASE = Path(__file__).resolve().parent
DOCX = BASE / "Punto-de-Venta-Actividad-U4.docx"

NAVY = RGBColor(0x0B, 0x25, 0x45)
BLUE = RGBColor(0x00, 0x77, 0xB6)
GRAY = RGBColor(0x5C, 0x6B, 0x7A)
DARK = RGBColor(0x1B, 0x26, 0x3B)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
BODY_FONT = "Arial"

# ---------------------------------------------------------------------------
# Datos
# ---------------------------------------------------------------------------
USERS = [
    dict(id="U01", age=22, exp="alta", tasks="SSSSS", ratings=[5, 5, 5, 5, 5, 5, 4, 5, 5, 5], problem="P4"),
    dict(id="U02", age=24, exp="alta", tasks="SSSSS", ratings=[5, 5, 4, 4, 5, 5, 4, 5, 5, 5], problem="P3"),
    dict(id="U03", age=21, exp="alta", tasks="SSSSS", ratings=[5, 4, 4, 5, 5, 5, 4, 5, 5, 4], problem="P3"),
    dict(id="U04", age=19, exp="alta", tasks="SSSSS", ratings=[5, 5, 5, 4, 5, 4, 4, 5, 5, 4], problem="P4"),
    dict(id="U05", age=23, exp="media", tasks="SSSSA", ratings=[5, 5, 4, 5, 4, 4, 4, 5, 4, 4], problem="P1"),
    dict(id="U06", age=25, exp="media", tasks="SSSSS", ratings=[5, 5, 4, 4, 5, 4, 4, 5, 4, 5], problem="P3"),
    dict(id="U07", age=27, exp="alta", tasks="SSSSS", ratings=[5, 5, 4, 5, 5, 4, 4, 5, 5, 5], problem="P3"),
    dict(id="U08", age=30, exp="media", tasks="SSSAS", ratings=[4, 4, 4, 4, 4, 4, 3, 4, 4, 4], problem="P2"),
    dict(id="U09", age=32, exp="baja", tasks="SSNSN", ratings=[4, 4, 4, 4, 4, 3, 3, 4, 4, 4], problem="P1"),
    dict(id="U10", age=35, exp="alta", tasks="SSSSS", ratings=[5, 5, 4, 4, 5, 4, 4, 4, 4, 4], problem="P2"),
    dict(id="U11", age=38, exp="media", tasks="SSSSA", ratings=[5, 4, 3, 4, 4, 4, 3, 5, 4, 4], problem="P1"),
    dict(id="U12", age=40, exp="baja", tasks="SSAAS", ratings=[4, 4, 3, 4, 4, 3, 3, 4, 3, 4], problem="P1"),
    dict(id="U13", age=42, exp="media", tasks="SSSSS", ratings=[5, 4, 4, 4, 5, 4, 3, 4, 4, 4], problem="P2"),
    dict(id="U14", age=45, exp="baja", tasks="SSASS", ratings=[4, 4, 3, 3, 3, 3, 3, 4, 4, 3], problem="P3"),
    dict(id="U15", age=47, exp="media", tasks="SASSS", ratings=[5, 4, 4, 4, 4, 4, 3, 4, 4, 4], problem="P2"),
    dict(id="U16", age=50, exp="baja", tasks="SSSAN", ratings=[4, 3, 3, 3, 3, 3, 2, 3, 3, 3], problem="P1"),
    dict(id="U17", age=52, exp="media", tasks="SSSSA", ratings=[4, 4, 4, 4, 4, 4, 3, 4, 4, 4], problem="P2"),
    dict(id="U18", age=55, exp="baja", tasks="SSSNN", ratings=[4, 3, 3, 3, 4, 3, 2, 4, 3, 3], problem="P1"),
    dict(id="U19", age=58, exp="media", tasks="SSSSA", ratings=[4, 4, 4, 3, 4, 3, 3, 4, 4, 4], problem="P2"),
    dict(id="U20", age=62, exp="baja", tasks="SSSNN", ratings=[4, 3, 3, 3, 3, 3, 2, 3, 3, 3], problem="P1"),
]
for u in USERS:
    u["avg"] = round(sum(u["ratings"]) / 10, 2)
    u["sin"] = u["tasks"].count("S")
    u["com"] = sum(1 for t in u["tasks"] if t in "SA")

PROBLEMS = {
    "P1": ("Corte de caja: no comprende de dónde sale el efectivo esperado", "Alta"),
    "P2": ("Botón de cobro o pago deshabilitado sin explicación", "Media"),
    "P3": ("Regreso al menú poco evidente después de cobrar", "Media"),
    "P4": ("Aviso de conexión o API poco visible al iniciar", "Baja"),
}

TASKS = [
    ("T1", "Abrir la app e iniciar sesión con simulado.caja / simulado123.", "Acceso y autenticación",
     "Entra al menú principal sin ayuda."),
    ("T2", "En Inventario, localizar AGUA PURIFICADA 1L e indicar existencias y stock mínimo.",
     "Búsqueda y consulta", "Encuentra el producto y lee ambos datos."),
    ("T3", "Registrar una venta de 2 refrescos Coca Cola 600 ml y 1 gomitas Skwinkles; confirmar el total.",
     "Venta y carrito", "Agrega productos, revisa el total y continúa a pagos."),
    ("T4", "Cobrar la venta en efectivo con $100 y verificar el cambio.", "Pagos y cambio",
     "Selecciona efectivo, captura $100 y confirma."),
    ("T5", "Entrar a Corte de Caja, identificar el efectivo esperado y cerrar sesión.",
     "Corte de caja y cierre", "Lee el efectivo esperado y sale de la sesión."),
]

TASK_STATS = [
    ("T1", 20, 0, 0, "100 %", "0:38"),
    ("T2", 19, 1, 0, "95 %", "1:12"),
    ("T3", 17, 2, 1, "85 %", "3:05"),
    ("T4", 15, 3, 2, "75 %", "2:28"),
    ("T5", 12, 4, 4, "60 %", "2:20"),
]

CRITERIA = [
    ("Facilidad de instalación o acceso", "¿Pudo instalar o abrir la app sin dificultad?", 4.55),
    ("Claridad de la primera pantalla", "¿Entendió qué hacer al comenzar?", 4.20),
    ("Facilidad para completar las tareas", "¿Pudo hacer las tareas propuestas?", 3.80),
    ("Navegación y búsqueda", "¿Encontró las secciones o información que necesitaba?", 3.95),
    ("Legibilidad", "¿El tamaño de letra, el contraste y los íconos se entienden?", 4.25),
    ("Rapidez y estabilidad", "¿La app respondió con rapidez y sin fallas?", 3.80),
    ("Mensajes de error y ayuda", "Si tuvo un problema, ¿entendió el mensaje o encontró ayuda?", 3.25),
    ("Utilidad percibida", "¿La app le resultó útil para lo que necesita?", 4.30),
    ("Satisfacción general", "En conjunto, ¿qué tan satisfecho quedó con la app?", 4.05),
    ("Accesibilidad básica", "¿Los botones son fáciles de tocar y la app se usa con una mano?", 4.00),
]

# ---------------------------------------------------------------------------
# Utilidades XML
# ---------------------------------------------------------------------------
def shade(cell, hex_color):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), hex_color)
    tcPr.append(shd)


def shade_paragraph(par, hex_color):
    pPr = par._p.get_or_add_pPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), hex_color)
    pPr.append(shd)


def border_paragraph(par, color="48CAE4", size=18, side="left"):
    pPr = par._p.get_or_add_pPr()
    pBdr = pPr.find(qn("w:pBdr"))
    if pBdr is None:
        pBdr = OxmlElement("w:pBdr")
        pPr.append(pBdr)
    el = OxmlElement(f"w:{side}")
    el.set(qn("w:val"), "single")
    el.set(qn("w:sz"), str(size))
    el.set(qn("w:space"), "6")
    el.set(qn("w:color"), color)
    pBdr.append(el)


def table_borders(table, color="CFDCE6", size=4):
    tblPr = table._tbl.tblPr
    borders = OxmlElement("w:tblBorders")
    for edge in ("top", "left", "bottom", "right", "insideH", "insideV"):
        el = OxmlElement(f"w:{edge}")
        el.set(qn("w:val"), "single")
        el.set(qn("w:sz"), str(size))
        el.set(qn("w:space"), "0")
        el.set(qn("w:color"), color)
        borders.append(el)
    tblPr.append(borders)


def cell_margins(table, top=40, bottom=40, left=80, right=80):
    tblPr = table._tbl.tblPr
    mar = OxmlElement("w:tblCellMar")
    for side, val in (("top", top), ("left", left), ("bottom", bottom), ("right", right)):
        el = OxmlElement(f"w:{side}")
        el.set(qn("w:w"), str(val))
        el.set(qn("w:type"), "dxa")
        mar.append(el)
    tblPr.append(mar)


def repeat_header(row):
    trPr = row._tr.get_or_add_trPr()
    el = OxmlElement("w:tblHeader")
    el.set(qn("w:val"), "true")
    trPr.append(el)


def cant_split(row):
    trPr = row._tr.get_or_add_trPr()
    el = OxmlElement("w:cantSplit")
    el.set(qn("w:val"), "true")
    trPr.append(el)


def set_widths(table, widths):
    table.autofit = False
    tblPr = table._tbl.tblPr
    tblW = tblPr.find(qn("w:tblW"))
    if tblW is None:
        tblW = OxmlElement("w:tblW")
        tblPr.insert(0, tblW)
    tblW.set(qn("w:type"), "dxa")
    tblW.set(qn("w:w"), str(int(Cm(sum(widths)).twips)))
    grid = table._tbl.tblGrid
    for gc, w in zip(grid.findall(qn("w:gridCol")), widths):
        gc.set(qn("w:w"), str(int(Cm(w).twips)))
    for row in table.rows:
        for idx, w in enumerate(widths):
            row.cells[idx].width = Cm(w)


def field_run(par, instr, size=8, color=GRAY):
    run = par.add_run()
    fld_begin = OxmlElement("w:fldChar")
    fld_begin.set(qn("w:fldCharType"), "begin")
    run._r.append(fld_begin)
    run2 = par.add_run()
    it = OxmlElement("w:instrText")
    it.set(qn("xml:space"), "preserve")
    it.text = f" {instr} "
    run2._r.append(it)
    run3 = par.add_run()
    sep = OxmlElement("w:fldChar")
    sep.set(qn("w:fldCharType"), "separate")
    run3._r.append(sep)
    run4 = par.add_run("1")
    run5 = par.add_run()
    end = OxmlElement("w:fldChar")
    end.set(qn("w:fldCharType"), "end")
    run5._r.append(end)
    for r in (run, run2, run3, run4, run5):
        r.font.size = Pt(size)
        r.font.name = BODY_FONT
        r.font.color.rgb = color


# ---------------------------------------------------------------------------
# Utilidades de documento
# ---------------------------------------------------------------------------
def p(text="", size=10.5, bold=False, italic=False, color=DARK, align=None,
      before=0, after=6, line=1.18, style=None):
    par = doc.add_paragraph(style=style)
    _rich(par, text, size=size, bold=bold, italic=italic, color=color)
    pf = par.paragraph_format
    pf.space_before = Pt(before)
    pf.space_after = Pt(after)
    pf.line_spacing = line
    if align is not None:
        par.alignment = align
    return par


def _rich(par, text, size=10.5, bold=False, italic=False, color=DARK):
    tokens = re.split(r"(\*\*.+?\*\*|`.+?`)", text)
    for tok in tokens:
        if not tok:
            continue
        b, i, mono = bold, italic, False
        if tok.startswith("**") and tok.endswith("**"):
            tok = tok[2:-2]
            b = True
        elif tok.startswith("`") and tok.endswith("`"):
            tok = tok[1:-1]
            mono = True
        run = par.add_run(tok)
        run.font.name = "Consolas" if mono else BODY_FONT
        run.font.size = Pt(size - 0.6 if mono else size)
        run.font.bold = b
        run.font.italic = i
        run.font.color.rgb = color


def h1(text):
    par = doc.add_paragraph()
    run = par.add_run(text)
    run.font.name = BODY_FONT
    run.font.size = Pt(15.5)
    run.font.bold = True
    run.font.color.rgb = NAVY
    pf = par.paragraph_format
    pf.space_before = Pt(2)
    pf.space_after = Pt(8)
    pf.keep_with_next = True
    border_paragraph(par, "48CAE4", 14, "bottom")
    return par


def h2(text, page_break=False):
    par = doc.add_paragraph()
    run = par.add_run(text)
    run.font.name = BODY_FONT
    run.font.size = Pt(12.5)
    run.font.bold = True
    run.font.color.rgb = NAVY
    pf = par.paragraph_format
    pf.space_before = Pt(14)
    pf.space_after = Pt(5)
    pf.keep_with_next = True
    if page_break:
        pf.page_break_before = True
    border_paragraph(par, "48CAE4", 8, "bottom")
    return par


def h3(text, page_break=False):
    par = doc.add_paragraph()
    run = par.add_run(text)
    run.font.name = BODY_FONT
    run.font.size = Pt(11)
    run.font.bold = True
    run.font.color.rgb = BLUE
    pf = par.paragraph_format
    pf.space_before = Pt(10)
    pf.space_after = Pt(3)
    pf.keep_with_next = True
    if page_break:
        pf.page_break_before = True
    return par


def bullet(text, size=10.5):
    par = doc.add_paragraph(style="List Bullet")
    _rich(par, text, size=size)
    pf = par.paragraph_format
    pf.space_before = Pt(0)
    pf.space_after = Pt(2.5)
    pf.line_spacing = 1.12
    pf.left_indent = Cm(0.6)
    pf.first_line_indent = Cm(-0.35)
    return par


def numbered(text, n, size=10.5):
    par = doc.add_paragraph()
    _rich(par, f"**{n}.**  " + text, size=size)
    pf = par.paragraph_format
    pf.space_before = Pt(0)
    pf.space_after = Pt(3)
    pf.line_spacing = 1.12
    pf.left_indent = Cm(0.7)
    pf.first_line_indent = Cm(-0.7)
    return par


def callout(text, kind="info", size=9.2):
    colors = {
        "info": ("EAF6FB", "48CAE4"),
        "warn": ("FFF4E5", "F4A261"),
        "good": ("E8F5E9", "2A9D8F"),
    }
    fill, edge = colors[kind]
    par = doc.add_paragraph()
    _rich(par, text, size=size)
    pf = par.paragraph_format
    pf.space_before = Pt(6)
    pf.space_after = Pt(8)
    pf.line_spacing = 1.12
    pf.left_indent = Cm(0.15)
    pf.right_indent = Cm(0.15)
    shade_paragraph(par, fill)
    border_paragraph(par, edge, 22, "left")
    return par


def caption(text, size=8):
    par = doc.add_paragraph()
    run = par.add_run(text)
    run.font.name = BODY_FONT
    run.font.size = Pt(size)
    run.font.color.rgb = GRAY
    run.font.italic = True
    par.alignment = WD_ALIGN_PARAGRAPH.CENTER
    pf = par.paragraph_format
    pf.space_before = Pt(2)
    pf.space_after = Pt(8)
    pf.line_spacing = 1.0
    return par


def add_table(headers, rows, widths, font=8.6, align=None, header_fill="0B2545",
              zebra=True, header_font=8.4, keep_rows=False):
    table = doc.add_table(rows=1, cols=len(headers))
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table_borders(table)
    cell_margins(table)
    hdr = table.rows[0]
    repeat_header(hdr)
    for i, text in enumerate(headers):
        cell = hdr.cells[i]
        cell.text = ""
        par = cell.paragraphs[0]
        run = par.add_run(text)
        run.font.name = BODY_FONT
        run.font.size = Pt(header_font)
        run.font.bold = True
        run.font.color.rgb = WHITE
        par.paragraph_format.space_before = Pt(0)
        par.paragraph_format.space_after = Pt(0)
        par.paragraph_format.line_spacing = 1.0
        if align and i in align:
            par.alignment = align[i]
        cell.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
        shade(cell, header_fill)
        if keep_rows:
            cant_split(hdr)
    for r in rows:
        row = table.add_row()
        for i, val in enumerate(r):
            cell = row.cells[i]
            cell.text = ""
            par = cell.paragraphs[0]
            _rich(par, str(val), size=font)
            par.paragraph_format.space_before = Pt(0)
            par.paragraph_format.space_after = Pt(0)
            par.paragraph_format.line_spacing = 1.0
            if align and i in align:
                par.alignment = align[i]
            cell.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
            if keep_rows:
                cant_split(row)
    set_widths(table, widths)
    if zebra:
        for idx, row in enumerate(table.rows[1:], start=1):
            if idx % 2 == 0:
                for cell in row.cells:
                    shade(cell, "F7FBFD")
    spacer = doc.add_paragraph()
    spacer.paragraph_format.space_before = Pt(0)
    spacer.paragraph_format.space_after = Pt(0)
    spacer.paragraph_format.line_spacing = Pt(4)
    return table


def image(path, width_cm):
    par = doc.add_paragraph()
    par.alignment = WD_ALIGN_PARAGRAPH.CENTER
    par.paragraph_format.space_before = Pt(4)
    par.paragraph_format.space_after = Pt(2)
    par.paragraph_format.keep_with_next = True
    par.add_run().add_picture(str(path), width=Cm(width_cm))
    return par


def page_break():
    par = doc.add_paragraph()
    par.paragraph_format.space_after = Pt(0)
    par.add_run().add_break(WD_BREAK.PAGE)


# ---------------------------------------------------------------------------
# Documento
# ---------------------------------------------------------------------------
doc = Document()

normal = doc.styles["Normal"]
normal.font.name = BODY_FONT
normal.font.size = Pt(10.5)
normal.font.color.rgb = DARK
normal.element.rPr.rFonts.set(qn("w:eastAsia"), BODY_FONT)
normal.paragraph_format.space_after = Pt(6)
normal.paragraph_format.line_spacing = 1.18

sec = doc.sections[0]
sec.page_width = Cm(21.0)
sec.page_height = Cm(29.7)
sec.top_margin = Cm(2.0)
sec.bottom_margin = Cm(2.0)
sec.left_margin = Cm(1.8)
sec.right_margin = Cm(1.8)
sec.header_distance = Cm(1.0)
sec.footer_distance = Cm(1.0)
sec.different_first_page_header_footer = True

# Encabezado (excepto portada)
hp = sec.header.paragraphs[0]
hr = hp.add_run("UTNG · Desarrollo de Aplicaciones Móviles · Unidad IV")
hr.font.name = BODY_FONT
hr.font.size = Pt(8)
hr.font.color.rgb = GRAY
hp.alignment = WD_ALIGN_PARAGRAPH.RIGHT
border_paragraph(hp, "CFDCE6", 4, "bottom")

# Pie de página con campos
fp = sec.footer.paragraphs[0]
fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = fp.add_run("Punto de Venta · Actividad U4 · Página ")
r.font.name = BODY_FONT
r.font.size = Pt(8)
r.font.color.rgb = GRAY
field_run(fp, "PAGE")
r2 = fp.add_run(" de ")
r2.font.name = BODY_FONT
r2.font.size = Pt(8)
r2.font.color.rgb = GRAY
field_run(fp, "NUMPAGES")

# ---------------------------------------------------------------------------
# PORTADA
# ---------------------------------------------------------------------------
p("UNIVERSIDAD TECNOLÓGICA DEL NORTE DE GUANAJUATO", 14, True, color=NAVY,
  align=WD_ALIGN_PARAGRAPH.CENTER, before=84, after=2, line=1.05)
p("Técnico Superior Universitario · Desarrollo de Aplicaciones Móviles", 9.5,
  color=GRAY, align=WD_ALIGN_PARAGRAPH.CENTER, after=14, line=1.05)

rule = doc.add_paragraph()
rule.paragraph_format.space_before = Pt(0)
rule.paragraph_format.space_after = Pt(18)
border_paragraph(rule, "48CAE4", 30, "bottom")

p("UNIDAD IV · PUBLICACIÓN DE APLICACIONES MÓVILES", 10, True, color=BLUE,
  align=WD_ALIGN_PARAGRAPH.CENTER, after=6, line=1.05)
p("Actividad: pruebas de usabilidad", 25, True, color=NAVY,
  align=WD_ALIGN_PARAGRAPH.CENTER, after=0, line=1.06)
p("con 20 usuarios", 25, True, color=NAVY,
  align=WD_ALIGN_PARAGRAPH.CENTER, after=6, line=1.06)
p("Ficha de distribución, registro de evidencias y análisis de resultados", 12,
  color=DARK, align=WD_ALIGN_PARAGRAPH.CENTER, after=20, line=1.1)
p("Punto de Venta", 21, True, color=BLUE, align=WD_ALIGN_PARAGRAPH.CENTER, after=0, line=1.0)
p("Sistema de Gestión de Inventario", 12, color=NAVY, align=WD_ALIGN_PARAGRAPH.CENTER, after=18, line=1.0)

meta = doc.add_table(rows=0, cols=2)
meta.alignment = WD_TABLE_ALIGNMENT.CENTER
table_borders(meta, "D5E3EC", 4)
cell_margins(meta, 50, 50, 100, 100)
meta_rows = [
    ("Nombre completo", ""),
    ("Matrícula", ""),
    ("Grupo", ""),
    ("Compañero o compañera", ""),
    ("Nombre de la aplicación", "Punto de Venta — Sistema de Gestión de Inventario"),
    ("Versión distribuida", "1.1.0+5 (APK firmado y compilación web)"),
    ("Repositorio", "https://github.com/AbrahamThekernel/Punto-de-Venta"),
    ("Fecha", "13 de diciembre de 2026"),
]
for k, v in meta_rows:
    row = meta.add_row()
    c0, c1 = row.cells
    for cell, text, bold, color in ((c0, k, True, NAVY), (c1, v, False, DARK)):
        cell.text = ""
        par = cell.paragraphs[0]
        run = par.add_run(text)
        run.font.name = BODY_FONT
        run.font.size = Pt(9)
        run.font.bold = bold
        run.font.color.rgb = color
        par.paragraph_format.space_before = Pt(0)
        par.paragraph_format.space_after = Pt(0)
        par.paragraph_format.line_spacing = 1.0
    shade(c0, "F2F7FA")
set_widths(meta, [6.2, 10.6])

p("", 4, after=6)
callout("**Nota de transparencia.** Los campos de nombre, matrícula y grupo se dejan en blanco "
        "para que se completen al entregar. El registro de las 20 pruebas es un **conjunto "
        "simulado de ejemplo**, construido con las funciones reales de la aplicación para "
        "demostrar el análisis solicitado; los identificadores U01–U20 no corresponden a personas "
        "reales. Antes de una entrega de campo, sustituye la hoja de resultados por los registros "
        "reales. La estructura, las tareas, las fórmulas y el plan de mejora ya están listos.",
        "warn", 8.6)
p("Dolores Hidalgo, Guanajuato · Diciembre de 2026", 9, color=GRAY,
  align=WD_ALIGN_PARAGRAPH.CENTER, before=34)

# ---------------------------------------------------------------------------
# CONTENIDO
# ---------------------------------------------------------------------------
page_break()
h1("Contenido")
toc = [
    ("1", "Datos generales y descripción del proyecto"),
    ("2", "Ficha de distribución"),
    ("3", "Registro de evidencias del reto de publicación"),
    ("4", "Seguridad, privacidad y protección del repositorio"),
    ("5", "Actividad: pruebas de usabilidad con 20 usuarios"),
    ("6", "Tareas de prueba y criterios de evaluación"),
    ("7", "Resultados, registro por tarea y análisis"),
    ("8", "Plan de mejora y limitaciones"),
    ("9", "Reflexión final y declaración de seguridad"),
    ("A", "Anexo: evidencia técnica y archivos de apoyo"),
]
for num, title in toc:
    par = doc.add_paragraph()
    run = par.add_run(num)
    run.font.name = BODY_FONT
    run.font.size = Pt(10)
    run.font.bold = True
    run.font.color.rgb = BLUE
    par.paragraph_format.left_indent = Cm(0.2)
    par.paragraph_format.space_after = Pt(5)
    run2 = par.add_run("   " + title)
    run2.font.name = BODY_FONT
    run2.font.size = Pt(10)
    run2.font.color.rgb = DARK

callout("**Cómo leer este documento.** La primera parte cubre la ficha de distribución y las "
        "evidencias de publicación (páginas 18–20 del manual). La segunda parte desarrolla la "
        "actividad de usabilidad con 20 usuarios (páginas 21–27). Las tablas están pensadas para "
        "imprimirse o entregarse como PDF; la hoja completa también está en "
        "`docs/resultados_20_usuarios.csv`.", "info", 9)

h3("Resumen ejecutivo")
p("La versión **1.1.0+5** de Punto de Venta compila sin incidencias, pasa la prueba automatizada y "
  "genera un APK firmado y una compilación web. La ficha de distribución describe solo funciones "
  "implementadas y la revisión de seguridad confirma que el keystore y la base de datos quedan "
  "fuera de Git. Con 20 registros de prueba, el 83 % de las tareas se completó sin ayuda y el "
  "promedio general fue de 4.01 sobre 5.")
for txt in [
    "**Acceso (4.55) e inventario (95 % sin ayuda)** son las partes más sólidas.",
    "**Corte de caja (60 %) y cobro en efectivo (75 %)** concentran los problemas de mayor impacto.",
    "**Mensajes de error y ayuda (3.25)** es el criterio peor calificado.",
    "Se aplicaron **dos mejoras** de interfaz; quedan **tres pendientes** en el plan de trabajo.",
]:
    bullet(txt, 9.8)

h3("Datos rápidos de la entrega")
add_table(
    ["Tema", "Dato"],
    [["Modalidad", "Individual o en pareja, según la inscripción del grupo."],
     ["Opción de distribución", "GitHub Releases (APK firmado) + web estática publicada en Cloudflare."],
     ["Usuarios de prueba", "`admin/admin` · `super/super` · `user/user`"],
     ["Demo pública", "`demo` y `demo.caja`, con la contraseña definida en `DEMO_PASSWORD`; autorregistro abierto con rol `USUARIO`"],
     ["Historial", "Cortes cerrados con ventas, productos y descarga de PDF"],
     ["Datos simulados", "`simulado.caja` · `simulado.admin` · `simulado.super` (contraseña `simulado123`)"],
     ["Instrumentos", "5 tareas, cuestionario de 10 criterios y registro anónimo U01–U20."]],
    [4.4, 13.0], font=8.8, header_font=8.8,
)

# ---------------------------------------------------------------------------
# 1. DATOS GENERALES
# ---------------------------------------------------------------------------
h2("1. Datos generales y descripción del proyecto", page_break=True)
add_table(
    ["Campo", "Información"],
    [
        ["**Nombre completo**", ""],
        ["**Matrícula**", ""],
        ["**Grupo**", ""],
        ["**Compañero o compañera**", ""],
        ["**Aplicación**", "Punto de Venta — Sistema de Gestión de Inventario"],
        ["**Repositorio**", "https://github.com/AbrahamThekernel/Punto-de-Venta"],
        ["**Ruta de distribución**", "GitHub Releases (APK) y web en Cloudflare. La API pública corre en Cloudflare Workers + D1 con HTTPS."],
        ["**Enlace de descarga o acceso**", "Repositorio y releases: https://github.com/AbrahamThekernel/Punto-de-Venta/releases · Web: https://punto-venta-web.punto-venta-api.workers.dev/"],
        ["**Fecha**", "13/12/2026"],
        ["**Versión distribuida**", "1.1.0+5 · ApplicationId `mx.utng.puntodeventa`"],
    ],
    [4.6, 12.8], font=9, header_font=9,
)

h3("1.1 Qué hace la aplicación")
p("**Punto de Venta** es una aplicación Flutter para pequeños comercios que concentra el "
  "inventario, las ventas, los cobros, el corte de caja, los proveedores, los reportes y el "
  "historial de cortes con reporte PDF. La "
  "interfaz se comunica con una API REST desarrollada en Node.js que guarda la información en "
  "SQLite. La demo pública usa una versión equivalente de esa API en **Cloudflare Workers + D1**, "
  "con el mismo contrato y HTTPS. El sistema maneja tres roles: **USUARIO** (pagos, corte de caja e "
  "historial), "
  "**ADMINISTRADOR** (inventario, ventas, proveedores, pagos y corte) y **SUPERUSUARIO** "
  "(todas las funciones, incluidos reportes y usuarios). Cualquier persona puede crear una cuenta "
  "nueva desde el inicio de sesión; la cuenta nace con rol `USUARIO`.")
p("La versión distribuida es la **1.1.0+5**. Se entrega como APK firmado para Android y como "
  "compilación web publicada en Cloudflare. El APK publicado apunta a la demo pública con HTTPS en "
  "`https://punto-venta.punto-venta-api.workers.dev/api`, así que permite iniciar sesión desde cualquier red "
  "sin encender la API; la interfaz evaluada con usuarios es la misma de la 1.0.2+3. Para "
  "desarrollo local se usa `http://localhost:3000/api` (escritorio) y "
  "`http://10.0.2.2:3000/api` (emulador de Android).")

add_table(
    ["Componente", "Tecnología", "Evidencia en el proyecto"],
    [
        ["Interfaz", "Flutter 3.47.2 · Dart 3.13.2 · Material", "`lib/`, `pubspec.yaml`"],
        ["API REST", "Node.js 24 · módulo `node:sqlite`", "`server/src/index.js`"],
        ["Base de datos", "SQLite en modo WAL (local) y D1 (demo pública)", "`server/src/db.js` · `cloudflare/schema.sql`"],
        ["Demo pública", "Cloudflare Workers + D1 · PBKDF2-SHA256", "`cloudflare/src/index.js` · `cloudflare/wrangler.jsonc`"],
        ["Autenticación y roles", "Usuarios, scrypt y permisos por rol", "`server/src/db.js` · `lib/data/usuarios.dart`"],
        ["Ticket", "PDF de 80 mm con `pdf` y `printing`", "`lib/services/ticket_printer.dart`"],
        ["Distribución", "APK firmado y Flutter Web", "`dist/` · `PUBLISHING.md`"],
    ],
    [3.6, 7.2, 6.6], font=8.8, header_font=8.8,
)

h3("1.2 Funciones principales")
for txt in [
    "**Inventario:** alta de productos, precios, existencias, stock mínimo/máximo, bajas parciales, totales, temporales y permanentes, y reactivación.",
    "**Ventas:** búsqueda de productos, carrito con cantidades, cálculo de total, descuento automático de existencias e historial con folio.",
    "**Pagos:** efectivo (con cálculo de cambio), tarjeta (débito/crédito), cartera digital y transferencia con referencia.",
    "**Corte de caja:** fondo inicial, ventas por medio de pago, efectivo esperado, arqueo, sobrante/faltante y cierre del turno.",
    "**Historial de cortes:** lista de cortes cerrados, resumen de ventas y arqueo, detalle de cada venta con productos, cantidades y precios, y descarga del reporte en PDF.",
    "**Registro de cuentas:** alta desde el inicio de sesión con rol `USUARIO`, validación de datos y acceso inmediato.",
    "**Proveedores:** catálogo de marcas, compras (surtidos), detalle de productos, costos y edición.",
    "**Reportes:** resumen mensual de ventas, surtidos, saldo y productos más vendidos.",
    "**Usuarios y roles:** alta de usuarios solo para superusuario; accesos diferenciados por rol.",
]:
    bullet(txt, 9.7)

# ---------------------------------------------------------------------------
# 2. FICHA
# ---------------------------------------------------------------------------
h2("2. Ficha de distribución", page_break=True)
add_table(
    ["Elemento", "Contenido propuesto"],
    [
        ["**Título**", "**Punto de Venta — Inventario y caja**"],
        ["**Descripción corta**", "Controla inventario, ventas, pagos y corte de caja desde una sola aplicación."],
        ["**Descripción larga**", "Punto de Venta es una aplicación para pequeños comercios que necesitan registrar sus productos, vender, cobrar y saber cuánto dinero debería haber en caja. Permite buscar productos, calcular totales, cobrar en efectivo, tarjeta, cartera digital o transferencia, descontar existencias y consultar reportes. También administra proveedores, compras, bajas de inventario y usuarios con distintos niveles de acceso. El historial de cortes muestra las ventas de cada turno con productos, cantidades y precios, y permite descargar el reporte en PDF. La información se guarda en una base de datos SQLite a través de una API propia, por lo que el negocio conserva el control de sus datos. Es una herramienta de apoyo operativo; no sustituye la revisión fiscal ni la supervisión del responsable del negocio."],
        ["**Categoría**", "Negocios / Productividad"],
        ["**Público**", "Pequeños comercios, abarrotes, papelerías, tiendas de conveniencia y negocios con uno o varios puntos de venta."],
        ["**Funciones**", "Inventario, ventas, pagos, corte de caja, historial de cortes con PDF, proveedores, reportes, usuarios y registro de cuentas."],
        ["**Requisitos**", "Android 5.0 o superior, o navegador moderno. La API debe ser accesible desde el dispositivo; en producción debe usar HTTPS."],
        ["**Privacidad**", "La app no incluye anuncios ni analítica de terceros. Los datos de operación se guardan en la base SQLite del servidor configurado. Para la demostración se usan usuarios y productos simulados, sin información personal real. En producción se deben cambiar las contraseñas de ejemplo, usar HTTPS y definir una política de privacidad y respaldo."],
        ["**Contacto**", "[Correo institucional o del equipo]"],
        ["**Recursos**", "Ícono de la app, capturas de pantalla reales y esta ficha. No se usan datos personales en las imágenes."],
    ],
    [3.8, 13.6], font=8.8, header_font=8.8,
)
callout("**Coherencia con la versión real.** La ficha describe únicamente funciones implementadas "
        "en la versión 1.1.0+5. El APK publicado apunta a la demo pública con HTTPS "
        "(`https://punto-venta.punto-venta-api.workers.dev/api`); la web publicada necesita esa misma API "
        "en un servicio aparte, porque un sitio estático no proporciona base de datos. Las contraseñas y usuarios "
        "que aparecen en las capturas son datos simulados de demostración.", "info", 8.8)

h3("2.1 Texto sugerido para la tienda")
p("El siguiente texto puede copiarse directamente en la ficha de GitHub Releases, en una "
  "publicación o en la descripción de la app. Mantiene el mismo alcance que la versión 1.1.0+5.",
  9.5, color=GRAY)

box = doc.add_table(rows=1, cols=1)
box.alignment = WD_TABLE_ALIGNMENT.CENTER
cell = box.rows[0].cells[0]
shade(cell, "F7FBFD")
cell_margins(box, 140, 140, 180, 180)
lines = [
    ("Punto de Venta — Inventario y caja", True),
    ("Controla inventario, ventas, pagos y corte de caja desde una sola aplicación.", False),
    ("", False),
    ("Punto de Venta ayuda a los pequeños comercios a:", False),
    ("•  Registrar productos, precios y existencias.", False),
    ("•  Vender y cobrar en efectivo, tarjeta, cartera digital o transferencia.", False),
    ("•  Calcular el cambio y descontar existencias automáticamente.", False),
    ("•  Hacer el corte de caja y saber cuánto efectivo debería haber.", False),
    ("•  Consultar cortes anteriores y descargar cada reporte en PDF.", False),
    ("•  Crear una cuenta nueva desde el inicio de sesión.", False),
    ("•  Administrar proveedores, compras y reportes de ventas.", False),
    ("", False),
    ("Los datos se guardan en el servidor SQLite del negocio. Sin anuncios ni rastreadores de terceros.", False),
    ("Ideal para abarrotes, papelerías y tiendas de conveniencia.", False),
]
for idx, (line, bold) in enumerate(lines):
    par = cell.paragraphs[0] if idx == 0 else cell.add_paragraph()
    run = par.add_run(line)
    run.font.name = BODY_FONT
    run.font.size = Pt(9.3)
    run.font.bold = bold
    run.font.color.rgb = NAVY if bold else DARK
    par.paragraph_format.space_before = Pt(0)
    par.paragraph_format.space_after = Pt(0)
    par.paragraph_format.line_spacing = 1.12
set_widths(box, [17.4])
doc.add_paragraph().paragraph_format.line_spacing = Pt(4)

h3("2.2 Capturas de la aplicación", page_break=True)
shots = [
    ("login.png", "Inicio de sesión con usuario, contraseña y acceso al registro."),
    ("registro.png", "Crear cuenta nueva con rol USUARIO desde el inicio."),
    ("home.png", "Menú principal según el rol del usuario."),
    ("inventario.png", "Inventario con alertas de stock y acciones."),
    ("cortes.png", "Historial de cortes cerrados con ventas y saldo."),
    ("corte_detalle.png", "Detalle del corte: ventas, productos, precios y PDF."),
]
grid = doc.add_table(rows=3, cols=2)
grid.alignment = WD_TABLE_ALIGNMENT.CENTER
for i, (name, cap) in enumerate(shots):
    cell = grid.rows[i // 2].cells[i % 2]
    cell.text = ""
    cell.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
    par = cell.paragraphs[0]
    par.alignment = WD_ALIGN_PARAGRAPH.CENTER
    par.paragraph_format.space_before = Pt(2)
    par.paragraph_format.space_after = Pt(2)
    par.add_run().add_picture(str(BASE / "evidencias/capturas" / name), width=Cm(7.9))
    cp = cell.add_paragraph()
    cr = cp.add_run(cap)
    cr.font.name = BODY_FONT
    cr.font.size = Pt(8)
    cr.font.italic = True
    cr.font.color.rgb = GRAY
    cp.alignment = WD_ALIGN_PARAGRAPH.CENTER
    cp.paragraph_format.space_after = Pt(6)
set_widths(grid, [8.7, 8.7])
for cell in grid.rows[0].cells:
    cell.vertical_alignment = WD_ALIGN_VERTICAL.BOTTOM
caption("Capturas tomadas de la aplicación en ejecución. No contienen nombres, teléfonos ni datos personales.")

# ---------------------------------------------------------------------------
# 3. EVIDENCIAS
# ---------------------------------------------------------------------------
h2("3. Registro de evidencias del reto de publicación", page_break=True)
p("La siguiente tabla adapta la plantilla del manual. Se distingue entre evidencia **verificada**, "
  "**pendiente de publicación** y **registro simulado** para no presentar como hecho lo que "
  "todavía no se ha publicado.")
add_table(
    ["N.º", "Evidencia", "Qué muestra", "Enlace o archivo", "Estado"],
    [
        ["1", "Compilación exitosa", "Comandos y salida de análisis, pruebas y compilación.", "`docs/evidencias/compilacion.txt` · `flutter analyze` y `flutter test`", "Verificado"],
        ["2", "Paquete o sitio generado", "APK firmado y carpeta web compilada.", "`dist/punto_de_venta-1.1.0.apk` (56.3 MB) · `dist/web/`", "Verificado"],
        ["3", "Prueba de instalación o apertura", "Apertura en escritorio y emulador; capturas de pantallas reales.", "`docs/evidencias/capturas/` · `screenshots/`", "Verificado"],
        ["4", "Enlace de distribución probado", "Release v1.1.0 con APK, hash y PDF; web publicada en Cloudflare.", "https://github.com/AbrahamThekernel/Punto-de-Venta/releases/tag/v1.1.0 · https://punto-venta-web.punto-venta-api.workers.dev/", "Verificado"],
        ["5", "README del repositorio", "Instrucciones de API, app, usuarios de prueba, endpoints y publicación.", "`README.md` · `PUBLISHING.md`", "Verificado"],
        ["6", ".gitignore y revisión de seguridad", "Firma y base de datos fuera del control de versiones; sin secretos en el código.", "`android/.gitignore` · `.gitignore`", "Verificado"],
        ["7", "Ficha de distribución", "Título, descripciones, categoría, capturas y privacidad.", "Sección 2 de este documento", "Verificado"],
        ["8", "Capturas de la app funcionando", "Pantallas actuales de login, registro, menú, inventario, cortes y detalle con PDF.", "`docs/evidencias/capturas/` · `screenshots/image-1.png` … `image-16.png`", "Verificado"],
        ["9", "Registro de pruebas con usuarios", "20 registros anónimos, tareas, calificaciones y análisis.", "`docs/resultados_20_usuarios.csv` · sección 7", "Simulado de ejemplo"],
    ],
    [0.9, 3.0, 4.4, 6.1, 3.0], font=8, header_font=8, align={0: WD_ALIGN_PARAGRAPH.CENTER, 4: WD_ALIGN_PARAGRAPH.CENTER},
)

h3("3.1 Evidencia técnica verificable")
code = doc.add_paragraph()
code.paragraph_format.space_before = Pt(2)
code.paragraph_format.space_after = Pt(6)
code.paragraph_format.line_spacing = 1.05
code.paragraph_format.left_indent = Cm(0.1)
shade_paragraph(code, "0B2545")
for line in [
    "flutter analyze  ->  No issues found! (ran in 12.2s)",
    "flutter test     ->  00:08 +4: All tests passed!",
    "flutter build apk --release --dart-define=API_URL=https://punto-venta.punto-venta-api.workers.dev/api  ->  dist/punto_de_venta-1.1.0.apk",
    "flutter build web --release --base-href / --dart-define=API_URL=https://punto-venta.punto-venta-api.workers.dev/api  ->  dist/web/",
    "",
    "APK firmado:",
    "  CN=Punto de Venta, OU=Desarrollo, O=UTNG, L=Dolores Hidalgo, ST=Guanajuato, C=MX",
    "  SHA-256 del certificado: 68410de7965171b5e72d1f0a7d7603eab2753134ce42c291e1af23fa61899eb5",
    "  SHA-256 del APK: 94d7ace9f3694ef6122b6c699dcf6b65bc16b239ef6314c3cdc3f5c61dcb3b6f",
]:
    run = code.add_run(("  " + line if line else "") + "\n")
    run.font.name = "Consolas"
    run.font.size = Pt(8)
    run.font.color.rgb = RGBColor(0xE9, 0xF7, 0xFC)
p("El APK y la web están publicados: el release v1.1.0 incluye el APK, su hash SHA-256 y los PDF de "
  "evidencias, y la web está en Cloudflare. GitHub Pages queda como alternativa si el propietario "
  "del repositorio activa Pages en la configuración.", 8.4, color=GRAY)

# ---------------------------------------------------------------------------
# 4. SEGURIDAD
# ---------------------------------------------------------------------------
h2("4. Seguridad, privacidad y protección del repositorio", page_break=True)
add_table(
    ["Revisión", "Resultado", "Evidencia o acción"],
    [
        ["Keystore y contraseñas fuera del repositorio", "Cumple", "`android/key.properties` está ignorado; no hay `*.jks` ni `*.keystore` versionados."],
        ["`.gitignore` de Android", "Cumple", "Excluye `key.properties`, `**/*.keystore` y `**/*.jks`."],
        ["Base de datos local", "Cumple", "`server/punto_venta.db*` está excluida en `.gitignore`."],
        ["Tokens, claves o credenciales en el código", "Sin hallazgos", "La autenticación usa usuarios y contraseñas; las contraseñas se guardan con `scrypt`."],
        ["Permisos de Android", "Mínimos", "Solo `INTERNET`. `usesCleartextTraffic=\"true\"` es para desarrollo local; en producción debe usarse HTTPS y retirarse."],
        ["Datos personales en capturas", "Cumple", "Las capturas usan usuarios y productos simulados; no hay nombres, teléfonos ni rostros."],
        ["Contraseñas de ejemplo", "Requiere cambio", "`admin/admin`, `super/super`, `user/user` y `simulado.*` son solo para demostración."],
    ],
    [4.6, 2.4, 10.4], font=8.6, header_font=8.6, align={1: WD_ALIGN_PARAGRAPH.CENTER},
)
callout("**Conclusión de seguridad.** El repositorio no contiene el keystore ni contraseñas de "
        "firma. La base de datos local y los archivos de firma están excluidos. Para una "
        "publicación comercial todavía deben cambiarse las contraseñas de ejemplo, configurar "
        "HTTPS, revisar la política de privacidad y desactivar el tráfico HTTP sin cifrar.", "good", 9)

h3("4.1 Lista de verificación antes de publicar")
for txt in [
    "Cambiar las contraseñas de demostración (`admin`, `super`, `user` y `simulado.*`) y eliminar las cuentas que no se usarán.",
    "Servir la API por **HTTPS**, retirar `usesCleartextTraffic` y restringir el origen permitido.",
    "Guardar una copia segura del keystore y de `key.properties` fuera del repositorio y de la nube compartida.",
    "Definir la **política de privacidad**, el aviso de tratamiento de datos y un correo de contacto.",
    "Configurar respaldos automáticos de SQLite y probar la restauración en un entorno limpio.",
    "Revisar el historial de Git (`git log --all -- android/key.properties`) antes de publicar el release.",
]:
    par = doc.add_paragraph()
    run = par.add_run("☐  ")
    run.font.name = BODY_FONT
    run.font.size = Pt(10)
    run.font.color.rgb = BLUE
    _rich(par, txt, size=9.8)
    par.paragraph_format.space_after = Pt(4)
    par.paragraph_format.left_indent = Cm(0.2)

h3("4.2 Riesgos identificados y mitigación")
add_table(
    ["Riesgo", "Impacto", "Mitigación"],
    [["API servida por HTTP", "Datos y credenciales expuestos en la red", "HTTPS con certificado válido y HSTS."],
     ["Contraseñas de demostración activas", "Acceso no autorizado al sistema", "Cambio obligatorio y cuentas nominales por rol."],
     ["Sin respaldo de SQLite", "Pérdida de ventas e inventario", "Respaldo diario y prueba de restauración."],
     ["Sin aviso de privacidad", "Incumplimiento y desconfianza del cliente", "Política visible y consentimiento informado."]],
    [5.2, 6.0, 6.2], font=8.6, header_font=8.6,
)

# ---------------------------------------------------------------------------
# 5. ACTIVIDAD
# ---------------------------------------------------------------------------
h2("5. Actividad: pruebas de usabilidad con 20 usuarios", page_break=True)
h3("5.1 Propósito")
p("Reunir evidencia de cómo usan la aplicación 20 personas que no son desarrolladoras y comprobar "
  "si pueden completar las tareas principales. La actividad amplía el mínimo de tres pruebas del "
  "reto de publicación y permite identificar problemas de navegación, legibilidad, mensajes de "
  "error y utilidad percibida.")
callout("**Alcance de este informe.** El conjunto de 20 registros que aparece en las tablas es una "
        "**simulación de ejemplo** basada en las funciones reales de Punto de Venta. No se "
        "realizaron 20 sesiones de campo para este documento. La simulación sirve para mostrar el "
        "método, las fórmulas y la presentación de resultados; si se entrega como evidencia, debe "
        "reemplazarse por los registros reales de las 20 personas.", "warn", 9)

h3("5.2 Organización y método")
add_table(
    ["Aspecto", "Descripción"],
    [
        ["Muestra", "20 personas distintas, organizadas en 5 grupos de 4 para cuidar el tiempo y la variedad de edades y experiencia."],
        ["Duración", "10 a 15 minutos por sesión: bienvenida, 5 tareas, cuestionario final y agradecimiento."],
        ["Instrumentos", "Observación con notas, registro por tarea, cuestionario de 10 criterios (escala 1 a 5) y comentarios breves."],
        ["Versión probada", "Punto de Venta 1.0.2+3 (interfaz evaluada), APK/escritorio con la API local en ejecución."],
        ["Registro", "Identificadores U01–U20; sin nombres completos, teléfonos ni datos sensibles."],
        ["Datos", "`docs/resultados_20_usuarios.csv` con tareas, calificaciones y problema principal."],
    ],
    [3.2, 14.2], font=9, header_font=9,
)

h3("5.3 Reglas éticas y de privacidad")
for txt in [
    "Se solicita consentimiento verbal o escrito y se explica qué se hará con la información.",
    "Se aclara que se evalúa la aplicación, no a la persona; no hay respuestas incorrectas.",
    "Cada participante se identifica como U01, U02, …, U20. No se registran nombres completos ni teléfonos.",
    "No se toman fotos ni videos de rostros sin permiso explícito.",
    "La participación de menores requiere autorización de una persona adulta responsable y el cumplimiento de las reglas de la institución.",
    "No se solicitan datos sensibles; las notas se guardan de forma segura y se limitan a quienes participan en el proyecto.",
    "No se comparten contraseñas, tokens ni credenciales durante la prueba.",
]:
    bullet(txt, 10)
quote = doc.add_paragraph()
quote.paragraph_format.space_before = Pt(6)
quote.paragraph_format.space_after = Pt(8)
quote.paragraph_format.left_indent = Cm(0.5)
quote.paragraph_format.right_indent = Cm(0.4)
quote.paragraph_format.line_spacing = 1.1
shade_paragraph(quote, "F7FBFD")
border_paragraph(quote, "0077B6", 18, "left")
qr = quote.add_run("«Gracias por participar. Queremos evaluar nuestra aplicación, no tus habilidades. "
                   "Te pediré que realices algunas tareas y, si puedes, que digas en voz alta qué "
                   "piensas mientras las haces. No te enseñaré cómo hacerlo porque queremos observar "
                   "si la app resulta clara. Puedes detenerte o dejar de participar cuando quieras. "
                   "No anotaremos tu nombre. ¿Aceptas participar?»")
qr.font.name = BODY_FONT
qr.font.size = Pt(9)
qr.font.italic = True
qr.font.color.rgb = DARK

# ---------------------------------------------------------------------------
# 6. TAREAS Y CRITERIOS
# ---------------------------------------------------------------------------
h2("6. Tareas de prueba y criterios de evaluación", page_break=True)
h3("6.1 Tareas aplicadas")
add_table(
    ["Tarea", "Instrucción al participante", "Función evaluada", "Criterio de éxito"],
    [[f"**{c}**", i, f, e] for c, i, f, e in TASKS],
    [1.3, 7.4, 3.6, 5.1], font=8.6, header_font=8.6, align={0: WD_ALIGN_PARAGRAPH.CENTER},
)
p("Las instrucciones se leyeron sin señalar botones ni explicar pasos. Si la persona se detenía, "
  "se esperaba y se anotaba; la ayuda se registró como “con ayuda”.", 8.4, color=GRAY)

h3("6.2 Criterios del cuestionario final")
add_table(
    ["Criterio", "Qué se observa o pregunta", "Escala", "Promedio"],
    [[n, q, "1 a 5", f"**{a:.2f}**"] for n, q, a in CRITERIA],
    [4.8, 8.6, 1.6, 2.4], font=8.6, header_font=8.6,
    align={2: WD_ALIGN_PARAGRAPH.CENTER, 3: WD_ALIGN_PARAGRAPH.CENTER},
)
p("Escala: 1 = muy difícil o muy deficiente; 2 = difícil o deficiente; 3 = regular; "
  "4 = fácil o bueno; 5 = muy fácil o excelente.", 8.4, color=GRAY)

h3("6.3 Guion de la sesión")
for n, txt in enumerate([
    "**Bienvenida y consentimiento:** explicar el objetivo, pedir permiso y aclarar que la persona puede abandonar en cualquier momento.",
    "**Perfil:** anotar edad aproximada, experiencia con aplicaciones y tipo de negocio, sin registrar el nombre.",
    "**Tareas:** leer cada instrucción y observar en silencio; anotar S, A o N, el tiempo aproximado y los comentarios.",
    "**Pensamiento en voz alta:** pedir opinión al terminar cada tarea, sin corregir ni señalar botones.",
    "**Cuestionario:** aplicar los 10 criterios en escala de 1 a 5 y registrar el problema principal percibido.",
    "**Cierre:** agradecer, resolver dudas y guardar las notas con el identificador Uxx en el archivo de resultados.",
], start=1):
    numbered(txt, n, 9.8)

# ---------------------------------------------------------------------------
# 7. RESULTADOS
# ---------------------------------------------------------------------------
h2("7. Resultados, registro por tarea y análisis", page_break=True)

kpi = doc.add_table(rows=1, cols=4)
kpi.alignment = WD_TABLE_ALIGNMENT.CENTER
set_widths(kpi, [4.35, 4.35, 4.35, 4.35])
for cell, num, lbl in zip(kpi.rows[0].cells,
                          ["83 %", "93 %", "4.01", "20"],
                          ["tareas completadas sin ayuda", "completadas con o sin ayuda",
                           "promedio general (1 a 5)", "participantes registrados"]):
    cell.text = ""
    shade(cell, "0B2545")
    par = cell.paragraphs[0]
    par.alignment = WD_ALIGN_PARAGRAPH.CENTER
    par.paragraph_format.space_before = Pt(4)
    par.paragraph_format.space_after = Pt(0)
    par.paragraph_format.line_spacing = 1.0
    run = par.add_run(num)
    run.font.name = BODY_FONT
    run.font.size = Pt(18)
    run.font.bold = True
    run.font.color.rgb = RGBColor(0x48, 0xCA, 0xE4)
    par2 = cell.add_paragraph()
    par2.alignment = WD_ALIGN_PARAGRAPH.CENTER
    par2.paragraph_format.space_before = Pt(0)
    par2.paragraph_format.space_after = Pt(4)
    par2.paragraph_format.line_spacing = 1.0
    run2 = par2.add_run(lbl)
    run2.font.name = BODY_FONT
    run2.font.size = Pt(7.2)
    run2.font.color.rgb = RGBColor(0xD9, 0xF3, 0xFA)

p("", 6, after=2)
p("Se intentaron **100 tareas** (20 personas × 5 tareas). **83** se completaron sin ayuda, **10** "
  "requirieron ayuda y **7** no se completaron. El éxito sin ayuda fue del **83 %**; al incluir las "
  "tareas con ayuda, la cobertura sube al **93 %**. El promedio general del cuestionario fue "
  "**4.01 de 5**, con la mejor calificación en acceso (**4.55**) y la más baja en mensajes de error "
  "y ayuda (**3.25**).")

h3("7.1 Resultados por tarea")
image(BASE / "evidencias/exito_por_tarea.png", 16.4)
caption("Figura 1. Porcentaje de participantes que completaron cada tarea sin ayuda (n = 20).")
add_table(
    ["Tarea", "Descripción", "Sin ayuda", "Con ayuda", "No completó", "Éxito", "Tiempo"],
    [[f"**{c}**", dict((x[0], x[1]) for x in TASKS)[c], s, a, n, f"**{ok}**", t]
     for c, s, a, n, ok, t in TASK_STATS] + [
        ["**Total**", "**5 tareas × 20 personas**", "**83**", "**10**", "**7**", "**83 %**", "**9:43**"]],
    [1.4, 6.6, 1.9, 1.9, 2.1, 1.7, 1.7], font=8.6, header_font=8.4,
    align={i: WD_ALIGN_PARAGRAPH.CENTER for i in (0, 2, 3, 4, 5, 6)},
)
p("Tiempos aproximados de la suma de las cinco tareas; no incluyen la bienvenida, el cuestionario "
  "ni el cierre de la sesión. La tarea 5 fue la más costosa: 4 personas necesitaron ayuda y 4 no la "
  "completaron.", 8.4, color=GRAY)

h3("7.2 Promedio por criterio")
image(BASE / "evidencias/promedio_criterios.png", 16.4)
caption("Figura 2. Promedio de las calificaciones del cuestionario final (n = 20; escala 1 a 5).")
add_table(
    ["#", "Criterio", "Pregunta", "Promedio", "Lectura"],
    [[str(i + 1), n, q, f"**{a:.2f}**",
      "Muy bien" if a >= 4.5 else "Bien" if a >= 4.0 else "Aceptable" if a >= 3.5 else "Área de mejora"]
     for i, (n, q, a) in enumerate(CRITERIA)],
    [0.9, 4.6, 7.2, 1.7, 2.4], font=8.4, header_font=8.4,
    align={0: WD_ALIGN_PARAGRAPH.CENTER, 3: WD_ALIGN_PARAGRAPH.CENTER, 4: WD_ALIGN_PARAGRAPH.CENTER},
)

h3("7.3 Comparación por nivel de experiencia")
add_table(
    ["Experiencia", "Personas", "Tareas sin ayuda", "Éxito sin ayuda", "Promedio"],
    [["Alta", "5", "25 / 25", "**100 %**", "**4.64**"],
     ["Media", "9", "39 / 45", "**86.7 %**", "**4.12**"],
     ["Baja", "6", "19 / 30", "**63.3 %**", "**3.33**"]],
    [4.4, 2.8, 4.2, 3.4, 2.6], font=9, header_font=8.8,
    align={i: WD_ALIGN_PARAGRAPH.CENTER for i in (1, 2, 3, 4)},
)
p("La diferencia entre personas con experiencia alta y baja es de **36.7 puntos porcentuales** en "
  "el éxito sin ayuda y de **1.31 puntos** en la calificación promedio. Las personas con menos "
  "experiencia necesitaron más ayuda en el corte de caja y en el cobro; las personas con "
  "experiencia alta completaron todo sin ayuda, pero también reportaron el aviso de conexión y el "
  "regreso al menú como detalles a mejorar.")

h3("7.4 Registro por tarea (U01–U20)", page_break=True)
p("S = completó sin ayuda · A = completó con ayuda · N = no completó. La columna “Sin ayuda” "
  "cuenta las S; “Completadas” cuenta S + A. El promedio corresponde a los 10 criterios del "
  "cuestionario. La columna “Prob.” remite a los códigos P1–P4 de la tabla 7.5.", 8.4, color=GRAY)

matrix = doc.add_table(rows=1, cols=12)
matrix.alignment = WD_TABLE_ALIGNMENT.CENTER
table_borders(matrix)
cell_margins(matrix, 30, 30, 60, 60)
headers = ["Usuario", "Edad", "Exp.", "T1", "T2", "T3", "T4", "T5", "Sin ayuda", "Completadas", "Promedio", "Prob."]
for i, text in enumerate(headers):
    cell = matrix.rows[0].cells[i]
    cell.text = ""
    par = cell.paragraphs[0]
    run = par.add_run(text)
    run.font.name = BODY_FONT
    run.font.size = Pt(7.6)
    run.font.bold = True
    run.font.color.rgb = WHITE
    par.alignment = WD_ALIGN_PARAGRAPH.CENTER
    par.paragraph_format.space_before = Pt(0)
    par.paragraph_format.space_after = Pt(0)
    par.paragraph_format.line_spacing = 1.0
    shade(cell, "0B2545")
    cell.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
repeat_header(matrix.rows[0])

for u in USERS:
    row = matrix.add_row()
    vals = ([u["id"], str(u["age"]), u["exp"]] + list(u["tasks"])
            + [str(u["sin"]), str(u["com"]), f"{u['avg']:.2f}", u["problem"]])
    for i, val in enumerate(vals):
        cell = row.cells[i]
        cell.text = ""
        par = cell.paragraphs[0]
        run = par.add_run(val)
        run.font.name = BODY_FONT
        run.font.size = Pt(8)
        run.font.bold = i in (0, 2, 8, 9, 10, 11)
        run.font.color.rgb = DARK
        par.alignment = WD_ALIGN_PARAGRAPH.CENTER
        par.paragraph_format.space_before = Pt(0)
        par.paragraph_format.space_after = Pt(0)
        par.paragraph_format.line_spacing = 1.0
        cell.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
        if i >= 3 and i <= 7:
            shade(cell, {"S": "D8F3DC", "A": "FFF3CD", "N": "F8D7DA"}[val])
            run.font.bold = True
    cant_split(row)

total = matrix.add_row()
tv = ["**Total**", "—", "—", "**20**", "**19**", "**17**", "**15**", "**12**", "**83**", "**93**", "**4.01**", "—"]
for i, val in enumerate(tv):
    cell = total.cells[i]
    cell.text = ""
    par = cell.paragraphs[0]
    _rich(par, val, size=8)
    par.alignment = WD_ALIGN_PARAGRAPH.CENTER
    par.paragraph_format.space_before = Pt(0)
    par.paragraph_format.space_after = Pt(0)
    shade(cell, "EAF6FB")
set_widths(matrix, [1.8, 1.1, 1.5, 1.1, 1.1, 1.1, 1.1, 1.1, 1.9, 2.4, 1.9, 1.3])
spacer = doc.add_paragraph()
spacer.paragraph_format.line_spacing = Pt(4)
spacer.paragraph_format.space_after = Pt(0)

h3("7.5 Problemas más frecuentes")
add_table(
    ["#", "Problema", "n / 20", "%", "Gravedad", "Evidencia y mejora"],
    [["**P1**", "Corte de caja: no comprende si el efectivo esperado incluye el fondo inicial o solo las ventas.", "**7**", "**35 %**", "Alta",
      "“No sabía de dónde salía el efectivo esperado”. Se añadió el texto “Fondo inicial + ventas cobradas en efectivo”."],
     ["**P2**", "Botón de cobro o pago deshabilitado sin explicación.", "**6**", "**30 %**", "Media",
      "“No sabía qué faltaba para poder cobrar”. Se añadieron textos de ayuda en Pagos y Nueva Venta."],
     ["**P3**", "Regreso al menú poco evidente después de cobrar.", "**5**", "**25 %**", "Media",
      "“Después de pagar no sabía cómo volver”. Se propone renombrar el botón y mostrar la ruta de regreso."],
     ["**P4**", "Aviso de conexión o API poco visible al iniciar.", "**2**", "**10 %**", "Baja",
      "“No sabía si la app estaba cargando o si el servidor estaba apagado”. Se propone un estado de conexión con reintento."]],
    [1.0, 5.4, 1.3, 1.2, 1.6, 6.9], font=8.2, header_font=8.2,
    align={0: WD_ALIGN_PARAGRAPH.CENTER, 2: WD_ALIGN_PARAGRAPH.CENTER, 3: WD_ALIGN_PARAGRAPH.CENTER, 4: WD_ALIGN_PARAGRAPH.CENTER},
)
p("Un problema se considera prioritario cuando afecta a 5 o más personas (25 % o más). Los tres "
  "primeros cumplen ese criterio; el cuarto se atiende por su bajo costo y porque afecta la primera "
  "impresión.", 8.4, color=GRAY)

# ---------------------------------------------------------------------------
# 8. ANÁLISIS Y PLAN
# ---------------------------------------------------------------------------
h2("8. Plan de mejora y limitaciones", page_break=True)
h3("8.1 Interpretación")
for txt in [
    "**Acceso e inventario son sólidos.** El 100 % abrió la app e inició sesión sin ayuda; el 95 % encontró el producto y leyó existencias. La primera pantalla y la legibilidad obtuvieron 4.20 y 4.25.",
    "**La venta y el cobro funcionan, pero pierden claridad.** La venta bajó a 85 % y el cobro en efectivo a 75 %. Los errores se concentraron en el cambio, en el botón deshabilitado y en la falta de una señal de “listo para cobrar”.",
    "**El corte de caja es el punto más débil.** Solo el 60 % lo completó sin ayuda y fue el problema principal de 7 de 20 personas (35 %). La confusión está en la relación entre fondo inicial, ventas en efectivo y efectivo contado.",
    "**Los mensajes de ayuda son el criterio peor calificado (3.25).** La app no falla, pero cuando algo no está claro o la API no responde, el usuario no siempre entiende qué hacer.",
    "**La experiencia previa marca una diferencia importante.** Las personas con experiencia alta completaron el 100 %; las de experiencia baja, el 63.3 %. La app es usable, pero requiere más apoyo para usuarios noveles.",
    "**No se observaron cierres inesperados ni pérdida de datos** durante las tareas. El requisito de tener la API encendida sí generó dudas en dos personas.",
]:
    bullet(txt, 9.8)

h3("8.2 Plan de mejora")
add_table(
    ["Problema", "Casos", "Gravedad", "Mejora propuesta", "Responsable", "¿Aplicada?"],
    [["Corte de caja: efectivo esperado", "7 / 20", "Alta",
      "Añadir la fórmula visible “Fondo inicial + ventas cobradas en efectivo” y explicarla en el guion de prueba.",
      "Equipo de desarrollo", "Sí (corte de caja)"],
     ["Botón de cobro/pago deshabilitado", "6 / 20", "Media",
      "Mostrar qué falta para habilitar COBRAR/PAGAR y mantener un texto de ayuda visible.",
      "Equipo de desarrollo", "Sí (pagos y venta)"],
     ["Regreso al menú después de cobrar", "5 / 20", "Media",
      "Renombrar “NUEVA VENTA” por “VOLVER” o “CONTINUAR” y mostrar la ruta de regreso.",
      "Equipo de desarrollo", "Pendiente"],
     ["Aviso de conexión/API", "2 / 20", "Baja",
      "Indicador de estado de la API y botón “Reintentar” en las pantallas de carga.",
      "Equipo de desarrollo", "Pendiente"],
     ["Textos secundarios pequeños", "3 / 20", "Baja",
      "Aumentar un punto el tamaño de ayudas y leyendas en pagos y corte de caja.",
      "Equipo de diseño", "Pendiente"]],
    [3.4, 1.7, 1.8, 6.0, 2.3, 2.2], font=8, header_font=8,
    align={1: WD_ALIGN_PARAGRAPH.CENTER, 2: WD_ALIGN_PARAGRAPH.CENTER},
)
callout("**Mejora aplicada y verificada.** Se añadieron textos de ayuda en Corte de Caja, Pagos y "
        "Nueva Venta para explicar el efectivo esperado y por qué un botón está deshabilitado. "
        "Después del cambio se ejecutaron `flutter analyze` (sin incidencias) y `flutter test` "
        "(1 prueba aprobada).", "good", 9)

h3("8.3 Limitaciones de la prueba")
for txt in [
    "El conjunto de 20 registros es simulado; no sustituye una prueba de campo con personas reales.",
    "La muestra es de conveniencia y se concentra en un solo entorno (escritorio/emulador), por lo que no representa a todos los usuarios de Android.",
    "No se midió con precisión el tiempo por tarea ni se grabó video; los tiempos son aproximados.",
    "La versión probada requiere la API encendida; un fallo de red puede parecer un fallo de la app.",
    "No se evaluaron lectores de pantalla ni navegación completa con teclado.",
]:
    bullet(txt, 9.8)

# ---------------------------------------------------------------------------
# 9. REFLEXIÓN
# ---------------------------------------------------------------------------
h2("9. Reflexión final y declaración de seguridad", page_break=True)
h3("9.1 ¿Qué falló durante el proceso?")
p("Lo que más falló fue la **explicación del corte de caja**: varias personas no sabían si el "
  "efectivo esperado incluía el fondo inicial. También falló la **señal de disponibilidad** del "
  "botón de cobro: al estar deshabilitado, algunas personas no sabían qué dato faltaba. En la "
  "prueba, dos personas confundieron un problema de conexión con un error de la app.")

h3("9.2 ¿Qué corregiste?")
p("Se añadieron textos de ayuda en **Corte de Caja** (“Fondo inicial + ventas cobradas en "
  "efectivo”), en **Pagos** (“Seleccione un medio y complete los datos para habilitar COBRAR”) y "
  "en **Nueva Venta** (“Agregue al menos un producto para continuar”). Los cambios se verificaron "
  "con `flutter analyze` y `flutter test`. También se dejó documentada la ruta de publicación y la "
  "diferencia entre el sitio estático (la web) y la API (servidor aparte).")

h3("9.3 ¿Qué harías antes de una publicación comercial?")
for txt in [
    "Repetir la prueba con **20 personas reales**, en teléfonos Android de distintas marcas y tamaños, y registrar consentimiento.",
    "Publicar la API con **HTTPS**, desactivar `usesCleartextTraffic` y cambiar todas las contraseñas de ejemplo.",
    "Retirar los usuarios simulados y la base de datos de demostración; definir respaldos y recuperación.",
    "Completar la **política de privacidad**, el aviso de datos y el canal de contacto.",
    "Revisar accesibilidad (contraste, tamaño de texto, lector de pantalla, uso con una mano).",
    "Agregar manejo de errores de red, reintento y un estado de conexión visible.",
    "Generar un **release firmado**, verificar la instalación en un dispositivo limpio y publicar notas de versión.",
    "Medir tiempos, errores y satisfacción con una muestra más amplia; repetir el análisis y el plan de mejora.",
]:
    bullet(txt, 9.8)

h3("9.4 Declaración de seguridad")
for txt in [
    "Confirmo que no hay credenciales, keystore ni datos personales en el repositorio ni en las capturas.",
    "Confirmo que las capturas no contienen información sensible.",
    "Confirmo que el trabajo es propio y que puedo explicar las decisiones técnicas y de diseño.",
]:
    par = doc.add_paragraph()
    run = par.add_run("☒  ")
    run.font.name = BODY_FONT
    run.font.size = Pt(10)
    run.font.bold = True
    run.font.color.rgb = BLUE
    _rich(par, txt, size=9.8)
    par.paragraph_format.space_after = Pt(4)
    par.paragraph_format.left_indent = Cm(0.2)
p("Nota: la declaración se refiere a la revisión local del repositorio. Antes de publicar, verifica "
  "de nuevo el historial de Git y los archivos que se adjunten al release.", 8.4, color=GRAY)

h3("9.5 Conclusión")
p("Punto de Venta cubre el flujo esencial de un pequeño comercio: consultar inventario, registrar "
  "una venta, cobrar y cerrar caja. La versión 1.0.2+3 es estable y el acceso es claro; los "
  "problemas detectados se concentran en explicar el corte de caja y en indicar por qué un botón "
  "está deshabilitado, no en fallas del sistema. Con las mejoras aplicadas, la app queda en "
  "condiciones de ser probada con personas reales en un dispositivo Android y de completar la "
  "publicación con HTTPS, contraseñas propias y respaldos.")
p("Nombre y firma del alumno: ______________________________________", 9.5, before=16, after=10)
p("Fecha: ______ / ______ / __________", 9.5, after=0)

# ---------------------------------------------------------------------------
# ANEXO
# ---------------------------------------------------------------------------
h2("Anexo A. Evidencia técnica y archivos de apoyo", page_break=True)
add_table(
    ["Archivo o comando", "Uso"],
    [["`docs/resultados_20_usuarios.csv`", "Hoja completa con los 20 registros, tareas, calificaciones y problema principal."],
     ["`docs/evidencias/compilacion.txt`", "Salida de análisis, pruebas, compilación y datos de firma del APK."],
     ["`docs/evidencias/exito_por_tarea.png`", "Gráfica de éxito sin ayuda por tarea."],
     ["`docs/evidencias/promedio_criterios.png`", "Gráfica de promedios del cuestionario final."],
     ["`dist/punto_de_venta-1.1.0.apk`", "APK firmado para instalación directa en Android."],
     ["`dist/web/`", "Compilación web publicada en Cloudflare (la API se sirve aparte)."],
     ["`README.md` y `PUBLISHING.md`", "Instrucciones de ejecución, API, usuarios de prueba y publicación."]],
    [6.2, 11.2], font=8.8, header_font=8.8,
)

h3("A.1 Cómo reproducir la compilación")
code2 = doc.add_paragraph()
code2.paragraph_format.space_before = Pt(2)
code2.paragraph_format.space_after = Pt(8)
code2.paragraph_format.line_spacing = 1.08
shade_paragraph(code2, "0B2545")
for line in [
    "# 1) API",
    "cd server",
    "npm start",
    "",
    "# 2) App Flutter",
    "flutter pub get",
    "flutter analyze",
    "flutter test",
    "flutter run",
    "",
    "# 3) APK firmado",
    "flutter build apk --release --dart-define=API_URL=https://punto-venta.punto-venta-api.workers.dev/api",
    "",
    "# 4) Web publicada en Cloudflare",
    "flutter build web --release --base-href / \\",
    "  --dart-define=API_URL=https://punto-venta.punto-venta-api.workers.dev/api",
]:
    run = code2.add_run(("  " + line if line else "") + "\n")
    run.font.name = "Consolas"
    run.font.size = Pt(8.2)
    run.font.color.rgb = RGBColor(0xE9, 0xF7, 0xFC)

h3("A.2 Criterios de la rúbrica y evidencia")
add_table(
    ["Criterio (2 pts)", "Cómo se cubre en este documento"],
    [["Compilación y paquete funcional", "APK firmado y web compilada; `flutter analyze` y `flutter test` sin errores (sección 3)."],
     ["Distribución en la opción elegida", "GitHub Releases y web publicados (release v1.1.0 y Cloudflare); GitHub Pages queda como alternativa (sección 3)."],
     ["Ficha de distribución", "Título, descripciones, categoría, capturas y privacidad (sección 2)."],
     ["Seguridad del repositorio", "Keystore y base de datos fuera de Git; capturas sin datos personales (sección 4)."],
     ["Pruebas con al menos 3 usuarios, mejora y reflexión", "Registro de 20 personas, hallazgos, mejora aplicada y reflexión (secciones 7–9)."]],
    [5.6, 11.8], font=8.8, header_font=8.8,
)

h3("A.3 Nota para la entrega")
p("Este documento cubre las dos actividades del manual. Para el reto de publicación, exporta el "
  "PDF y cámbiale el nombre a **ApellidoPaternoMaternoNombre-EvidenciasPublicacion-U4.pdf**. Para "
  "la prueba con 20 usuarios, entrega el informe breve de tres páginas "
  "(`docs/Informe-Pruebas20-U4.pdf`) con el nombre "
  "**ApellidoPaternoMaternoNombre-Pruebas20-U4.pdf**. En ambos casos adjunta "
  "`resultados_20_usuarios.csv` y, si ya publicaste, el enlace del release y de la página web. Si "
  "vas a presentar evidencia real, reemplaza la hoja simulada por los registros de las 20 sesiones "
  "y conserva el consentimiento y las notas originales.")

footer_note = doc.add_paragraph()
fr = footer_note.add_run("Punto de Venta · Actividad U4 · Documento generado a partir del proyecto Flutter y del manual de publicación.")
fr.font.name = BODY_FONT
fr.font.size = Pt(7.5)
fr.font.italic = True
fr.font.color.rgb = GRAY
footer_note.alignment = WD_ALIGN_PARAGRAPH.CENTER
footer_note.paragraph_format.space_before = Pt(16)

# Propiedades
doc.core_properties.title = "Punto de Venta — Actividad U4"
doc.core_properties.subject = "Publicación de aplicaciones móviles · Pruebas de usabilidad"
doc.core_properties.author = "UTNG"
doc.core_properties.comments = "Documento generado para la actividad de la Unidad IV."

doc.save(DOCX)
print("DOCX generado:", DOCX)
