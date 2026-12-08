# -*- coding: utf-8 -*-
"""Informe breve (3 páginas) de las pruebas de usabilidad con 20 usuarios."""
from pathlib import Path
import re

from docx import Document
from docx.enum.table import WD_ALIGN_VERTICAL, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

BASE = Path(__file__).resolve().parent
DOCX = BASE / "Informe-Pruebas20-U4.docx"

NAVY = RGBColor(0x0B, 0x25, 0x45)
BLUE = RGBColor(0x00, 0x77, 0xB6)
GRAY = RGBColor(0x5C, 0x6B, 0x7A)
DARK = RGBColor(0x1B, 0x26, 0x3B)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
FONT = "Arial"


def shade(cell, color):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), color)
    tcPr.append(shd)


def shade_par(par, color):
    pPr = par._p.get_or_add_pPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), color)
    pPr.append(shd)


def border_par(par, color, size, side="left"):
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


def heading(text, size=11.2, before=9, after=3, page_break=False):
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


def bullet(text, size=9.2):
    p = doc.add_paragraph(style="List Bullet")
    rich(p, text, size)
    pf = p.paragraph_format
    pf.space_before = Pt(0)
    pf.space_after = Pt(2)
    pf.line_spacing = 1.06
    pf.left_indent = Cm(0.5)
    pf.first_line_indent = Cm(-0.3)
    return p


def caption(text):
    p = doc.add_paragraph()
    r = p.add_run(text)
    r.font.name = FONT
    r.font.size = Pt(7.6)
    r.font.italic = True
    r.font.color.rgb = GRAY
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(1)
    p.paragraph_format.space_after = Pt(5)
    p.paragraph_format.line_spacing = 1.0


def table(headers, rows, widths, font=8.2, align=None):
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
            rich(p, str(val), size=font)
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
sec.different_first_page_header_footer = False

hp = sec.header.paragraphs[0]
hr = hp.add_run("UTNG · Desarrollo de Aplicaciones Móviles · Unidad IV")
hr.font.name = FONT
hr.font.size = Pt(7.5)
hr.font.color.rgb = GRAY
hp.alignment = WD_ALIGN_PARAGRAPH.RIGHT

fp = sec.footer.paragraphs[0]
fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = fp.add_run("Punto de Venta · Informe de pruebas · Página ")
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
# PÁGINA 1
# ---------------------------------------------------------------------------
para("UNIVERSIDAD TECNOLÓGICA DEL NORTE DE GUANAJUATO", 8.6, True, color=NAVY,
     align=WD_ALIGN_PARAGRAPH.CENTER, after=1, line=1.0)
para("Técnico Superior Universitario · Desarrollo de Aplicaciones Móviles", 7.8, color=GRAY,
     align=WD_ALIGN_PARAGRAPH.CENTER, after=8, line=1.0)
para("Informe de pruebas de usabilidad con 20 usuarios", 17, True, color=NAVY,
     align=WD_ALIGN_PARAGRAPH.CENTER, after=2, line=1.02)
para("Punto de Venta — Sistema de Gestión de Inventario · Versión 1.0.3+4", 10, color=BLUE,
     align=WD_ALIGN_PARAGRAPH.CENTER, after=8)

meta = doc.add_table(rows=2, cols=4)
meta.alignment = WD_TABLE_ALIGNMENT.CENTER
table_borders(meta, "D5E3EC")
cell_margins(meta, 30, 30, 70, 70)
meta_vals = [("Nombre completo:", ""), ("Matrícula:", ""),
             ("Grupo:", ""), ("Fecha:", "07/12/2026")]
for idx, (k, v) in enumerate(meta_vals):
    c = meta.rows[idx // 2].cells[(idx % 2) * 2]
    c.text = ""
    p = c.paragraphs[0]
    r = p.add_run(k)
    r.font.name = FONT
    r.font.size = Pt(8.2)
    r.font.bold = True
    r.font.color.rgb = NAVY
    p.paragraph_format.space_after = Pt(0)
    shade(c, "F2F7FA")
    c2 = meta.rows[idx // 2].cells[(idx % 2) * 2 + 1]
    c2.text = ""
    p2 = c2.paragraphs[0]
    r2 = p2.add_run(v)
    r2.font.name = FONT
    r2.font.size = Pt(8.2)
    r2.font.color.rgb = DARK
    p2.paragraph_format.space_after = Pt(0)
set_widths(meta, [3.6, 4.9, 2.6, 3.3])

heading("1. Objetivo y alcance", 11.2, before=8)
para("Comprobar si **20 personas sin conocimientos de desarrollo** pueden completar las tareas "
     "esenciales de Punto de Venta y detectar los problemas de usabilidad que más afectan su "
     "experiencia. La prueba amplía el mínimo de tres usuarios del reto de publicación.")
para("**Alcance.** Los 20 registros de este informe son un **conjunto simulado de ejemplo** "
     "construido con las funciones reales de la aplicación; los identificadores U01–U20 no "
     "corresponden a personas reales. El método, las fórmulas y el plan de mejora sí son "
     "aplicables a una prueba de campo y deben sustituirse por los registros verdaderos antes de "
     "una entrega con evidencia real.", after=2)

heading("2. Método", 11.2)
table(
    ["Aspecto", "Descripción"],
    [["Muestra", "20 personas (U01–U20), 5 grupos de 4; edades de 19 a 62 años; experiencia alta, media y baja."],
     ["Duración", "10 a 15 minutos por sesión: bienvenida, 5 tareas, cuestionario y cierre."],
     ["Instrumentos", "Observación con notas, registro S/A/N por tarea y cuestionario de 10 criterios (escala 1 a 5)."],
     ["Ética y datos", "Consentimiento verbal, registro anónimo, sin nombres, teléfonos ni imágenes de rostros."],
     ["Versión probada", "Punto de Venta 1.0.2+3 (misma interfaz que la 1.0.3+4), con la API local en ejecución."]],
    [3.0, 14.6], font=8.2,
)

heading("3. Tareas aplicadas", 11.2)
table(
    ["Tarea", "Instrucción al participante", "Criterio de éxito"],
    [["T1", "Abrir la app e iniciar sesión con simulado.caja / simulado123.", "Entra al menú principal sin ayuda."],
     ["T2", "En Inventario, localizar AGUA PURIFICADA 1L e indicar existencias y stock mínimo.", "Encuentra el producto y lee ambos datos."],
     ["T3", "Registrar una venta de 2 refrescos Coca Cola 600 ml y 1 gomitas Skwinkles.", "Agrega productos, revisa el total y continúa a pagos."],
     ["T4", "Cobrar la venta en efectivo con $100 y verificar el cambio.", "Selecciona efectivo, captura $100 y confirma."],
     ["T5", "Entrar a Corte de Caja, identificar el efectivo esperado y cerrar sesión.", "Lee el efectivo esperado y sale de la sesión."]],
    [1.2, 10.2, 6.2], font=8.0, align={0: WD_ALIGN_PARAGRAPH.CENTER},
)

kpi = doc.add_table(rows=1, cols=4)
kpi.alignment = WD_TABLE_ALIGNMENT.CENTER
set_widths(kpi, [4.4, 4.4, 4.4, 4.4])
for cell, num, lbl in zip(kpi.rows[0].cells, ["83 %", "93 %", "4.01", "20"],
                          ["tareas sin ayuda", "completadas", "promedio / 5", "usuarios"]):
    cell.text = ""
    shade(cell, "0B2545")
    p = cell.paragraphs[0]
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(2)
    p.paragraph_format.space_after = Pt(0)
    p.paragraph_format.line_spacing = 1.0
    r = p.add_run(num)
    r.font.name = FONT
    r.font.size = Pt(15)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x48, 0xCA, 0xE4)
    p2 = cell.add_paragraph()
    p2.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p2.paragraph_format.space_before = Pt(0)
    p2.paragraph_format.space_after = Pt(2)
    p2.paragraph_format.line_spacing = 1.0
    r2 = p2.add_run(lbl)
    r2.font.name = FONT
    r2.font.size = Pt(7)
    r2.font.color.rgb = RGBColor(0xD9, 0xF3, 0xFA)

heading("3.1 Cuestionario de cierre", 10.2, before=7)
para("Al terminar las cinco tareas se aplicaron diez criterios con escala de 1 a 5: "
     "**acceso, primera pantalla, facilidad de las tareas, navegación, legibilidad, rapidez, "
     "mensajes de error, utilidad, satisfacción y accesibilidad**. Cada sesión se registró con un "
     "identificador anónimo y el resultado por tarea:", after=3)
table(
    ["Registro", "Significado"],
    [["**S**", "Completó la tarea sin ayuda."],
     ["**A**", "Completó la tarea, pero necesitó una pista del observador."],
     ["**N**", "No completó la tarea o abandonó."]],
    [2.2, 15.4], font=8.2, align={0: WD_ALIGN_PARAGRAPH.CENTER},
)

heading("Resumen de hallazgos", 11.2, before=10)
table(
    ["Hallazgo", "Evidencia", "Prioridad"],
    [["Corte de caja poco claro", "60 % de éxito; 7 de 20 personas lo señalaron como su problema principal.", "Alta"],
     ["Cobro deshabilitado sin explicación", "75 % de éxito en efectivo; 6 de 20 no sabían qué dato faltaba.", "Media"],
     ["Mensajes de error y ayuda", "3.25 de 5, el criterio peor calificado del cuestionario.", "Media"]],
    [5.0, 10.0, 2.4], font=8.2, align={2: WD_ALIGN_PARAGRAPH.CENTER},
)

# ---------------------------------------------------------------------------
# PÁGINA 2
# ---------------------------------------------------------------------------
heading("4. Resultados por tarea", 11.2, page_break=True)
img_p = doc.add_paragraph()
img_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
img_p.paragraph_format.space_before = Pt(0)
img_p.paragraph_format.space_after = Pt(0)
img_p.add_run().add_picture(str(BASE / "evidencias/exito_por_tarea.png"), width=Cm(12.6))
caption("Figura 1. Participantes que completaron cada tarea sin ayuda (n = 20).")
table(
    ["Tarea", "Sin ayuda", "Con ayuda", "No completó", "Éxito", "Tiempo"],
    [["T1", "20", "0", "0", "100 %", "0:38"],
     ["T2", "19", "1", "0", "95 %", "1:12"],
     ["T3", "17", "2", "1", "85 %", "3:05"],
     ["T4", "15", "3", "2", "75 %", "2:28"],
     ["T5", "12", "4", "4", "60 %", "2:20"],
     ["**Total**", "**83**", "**10**", "**7**", "**83 %**", "**9:43**"]],
    [2.2, 2.2, 2.2, 2.4, 2.0, 2.0], font=8.4,
    align={i: WD_ALIGN_PARAGRAPH.CENTER for i in range(6)},
)

heading("5. Promedio por criterio", 11.2)
crit = [("Instalación o acceso", 4.55), ("Primera pantalla", 4.20),
        ("Facilidad de tareas", 3.80), ("Navegación y búsqueda", 3.95),
        ("Legibilidad", 4.25), ("Rapidez y estabilidad", 3.80),
        ("Mensajes de error", 3.25), ("Utilidad percibida", 4.30),
        ("Satisfacción general", 4.05), ("Accesibilidad", 4.00)]
rows = []
for i in range(5):
    a, b = crit[i], crit[i + 5]
    rows.append([a[0], f"**{a[1]:.2f}**", b[0], f"**{b[1]:.2f}**"])
table(["Criterio", "Prom.", "Criterio", "Prom."], rows,
      [6.6, 2.0, 6.9, 2.0], font=8.3,
      align={1: WD_ALIGN_PARAGRAPH.CENTER, 3: WD_ALIGN_PARAGRAPH.CENTER})
para("Escala: 1 = muy deficiente; 3 = regular; 5 = excelente. El promedio general fue **4.01**. "
     "La diferencia principal aparece entre experiencia alta (4.64) y baja (3.33).", 7.8, color=GRAY)

heading("6. Comparación por experiencia", 11.2)
table(
    ["Experiencia", "Personas", "Tareas sin ayuda", "Éxito", "Promedio"],
    [["Alta", "5", "25 / 25", "100 %", "4.64"],
     ["Media", "9", "39 / 45", "86.7 %", "4.12"],
     ["Baja", "6", "19 / 30", "63.3 %", "3.33"]],
    [4.4, 2.8, 4.2, 3.2, 2.8], font=8.4,
    align={i: WD_ALIGN_PARAGRAPH.CENTER for i in (1, 2, 3, 4)},
)
para("El patrón es consistente: a menor experiencia previa, más ayuda y más errores en el corte de "
     "caja y en el cobro. Las personas con experiencia alta completaron todo sin apoyo, pero también "
     "señalaron el aviso de conexión y el regreso al menú como detalles a mejorar. La app es usable, "
     "aunque necesita más guía para usuarios noveles.", 8.6, color=GRAY)

heading("6.1 Comentarios recogidos en las sesiones", 10.2, before=7)
for txt in [
    "“Al final ya supe cuánto efectivo debía tener, pero al principio no sabía si el fondo contaba.” — U04, experiencia baja.",
    "“El botón de cobrar estaba gris y no decía qué faltaba; le moví hasta que apareció.” — U11, experiencia media.",
    "“Buscar el producto fue rápido; me gustó que se viera el stock y el mínimo juntos.” — U07, experiencia alta.",
]:
    bullet(txt, 8.6)

# ---------------------------------------------------------------------------
# PÁGINA 3
# ---------------------------------------------------------------------------
heading("7. Problemas y plan de mejora", 11.2, page_break=True)
table(
    ["Código", "Problema observado", "n / 20", "Gravedad", "Acción"],
    [["**P1**", "No comprende de dónde sale el efectivo esperado en el corte de caja.", "7 (35 %)", "Alta",
      "Texto “Fondo inicial + ventas cobradas en efectivo”. **Aplicado.**"],
     ["**P2**", "Botón de cobro o pago deshabilitado sin explicación.", "6 (30 %)", "Media",
      "Ayuda visible sobre los datos que faltan. **Aplicado.**"],
     ["**P3**", "Regreso al menú poco evidente después de cobrar.", "5 (25 %)", "Media",
      "Renombrar el botón y mostrar la ruta de regreso. Pendiente."],
     ["**P4**", "Aviso de conexión o API poco visible al iniciar.", "2 (10 %)", "Baja",
      "Indicador de estado y botón “Reintentar”. Pendiente."]],
    [1.4, 7.0, 1.9, 1.8, 5.5], font=8.0,
    align={0: WD_ALIGN_PARAGRAPH.CENTER, 2: WD_ALIGN_PARAGRAPH.CENTER, 3: WD_ALIGN_PARAGRAPH.CENTER},
)

heading("8. Limitaciones del estudio", 11.2)
for txt in [
    "El conjunto de 20 registros es simulado; no sustituye una prueba de campo con personas reales.",
    "La muestra es de conveniencia y se concentró en un solo entorno (escritorio y emulador), por lo que no representa a todos los dispositivos Android.",
    "Los tiempos son aproximados: no se grabó video ni se midió con cronómetro.",
    "No se evaluaron lectores de pantalla ni navegación completa con teclado.",
]:
    bullet(txt, 8.8)

heading("9. Análisis de resultados", 11.2)
for txt in [
    "**Acceso e inventario son sólidos:** 100 % inició sesión y 95 % encontró el producto sin ayuda; acceso fue el criterio mejor calificado (4.55).",
    "**La venta y el cobro pierden claridad:** la venta bajó a 85 % y el cobro en efectivo a 75 %; los errores se concentraron en el cambio y en el botón deshabilitado.",
    "**El corte de caja es el punto más débil:** solo 60 % lo completó sin ayuda y fue el problema principal de 7 de 20 personas.",
    "**Los mensajes de error y ayuda son el criterio peor calificado (3.25):** la app no falla, pero el usuario no siempre sabe qué hacer cuando algo no está claro.",
    "**La experiencia previa marca una diferencia de 36.7 puntos porcentuales** entre el grupo alto y el bajo (100 % contra 63.3 %).",
    "**No se observaron cierres inesperados ni pérdida de datos** durante las tareas; el requisito de tener la API encendida generó dudas en dos personas.",
]:
    bullet(txt, 9.0)

heading("10. Reflexión y conclusión", 11.2)
para("Lo que más falló fue la **explicación del corte de caja** y la **señal de disponibilidad** "
     "del botón de cobro. Se corrigieron ambos puntos con textos de ayuda en Corte de Caja, Pagos y "
     "Nueva Venta, verificados con `flutter analyze` y `flutter test`. Antes de publicar, falta "
     "repetir la prueba con 20 personas reales, servir la API por HTTPS, cambiar las contraseñas de "
     "ejemplo y definir la política de privacidad y los respaldos.")
para("En conjunto, Punto de Venta es usable para el flujo esencial y está cerca de una publicación "
     "responsable; los hallazgos se concentran en explicar mejor el dinero y el estado de los "
     "botones, no en fallas del sistema.", after=8)

heading("Anexo. Archivos de apoyo", 10.2, before=6)
table(
    ["Archivo", "Contenido"],
    [["`resultados_20_usuarios.csv`", "Registro completo U01–U20: perfil, resultado por tarea, diez criterios y problema principal."],
     ["`evidencias/exito_por_tarea.png`", "Gráfica de la figura 1 (éxito sin ayuda por tarea)."],
     ["`evidencias/promedio_criterios.png`", "Gráfica de promedios de los diez criterios."],
     ["`Punto-de-Venta-Actividad-U4.pdf`", "Documento completo con ficha de publicación, capturas y evidencias técnicas."]],
    [5.8, 11.8], font=8.0,
)
para("Estos archivos se entregan junto con el informe y permiten recalcular cada porcentaje de las "
     "tablas.", 7.8, color=GRAY, after=12)

para("Nombre y firma del alumno: ______________________________________", 9.2, after=6)
para("Fecha: ______ / ______ / __________", 9.2)

doc.core_properties.title = "Punto de Venta — Informe de pruebas con 20 usuarios"
doc.core_properties.subject = "Unidad IV · Pruebas de usabilidad"
doc.core_properties.author = "UTNG"

doc.save(DOCX)
print("DOCX generado:", DOCX)
