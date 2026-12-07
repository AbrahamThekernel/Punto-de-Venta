# -*- coding: utf-8 -*-
"""Regenera las gráficas del informe con etiquetas consistentes."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

BASE = Path(__file__).resolve().parent
OUT = BASE / "evidencias"
NAVY = (11, 37, 69)
BLUE = (0, 119, 182)
LIGHT = (72, 202, 228)
GRAY = (92, 107, 122)


def font(size, bold=False):
    name = "Arial_Bold.ttf" if bold else "Arial.ttf"
    return ImageFont.truetype(str(BASE.parent / "assets" / "fonts" / name), size)


# ---------------------------------------------------------------------------
# Figura 1: éxito sin ayuda por tarea
# ---------------------------------------------------------------------------
img = Image.new("RGB", (1400, 820), "white")
d = ImageDraw.Draw(img)
d.text((70, 42), "Éxito sin ayuda por tarea (n = 20)", font=font(42, True), fill=NAVY)

vals = [100, 95, 85, 75, 60]
labels = [
    "T1\nAbrir e iniciar\nsesión",
    "T2\nConsultar\ninventario",
    "T3\nRegistrar\nventa",
    "T4\nCobrar en\nefectivo",
    "T5\nCorte de\ncaja",
]
base_y, chart_h, left, bw, gap = 610, 420, 110, 150, 72
for i, (v, lab) in enumerate(zip(vals, labels)):
    x = left + i * (bw + gap)
    h = int(chart_h * v / 100)
    d.rounded_rectangle([x, base_y - h, x + bw, base_y], radius=14, fill=BLUE)
    d.text((x + bw // 2, base_y - h - 44), f"{v} %", font=font(33, True), fill=NAVY, anchor="mm")
    for j, line in enumerate(lab.split("\n")):
        d.text((x + bw // 2, base_y + 28 + j * 31), line, font=font(22), fill=GRAY, anchor="ma")
d.line([left - 14, base_y, left + 5 * (bw + gap) - gap + 14, base_y], fill=NAVY, width=3)

img.save(OUT / "exito_por_tarea.png")

# ---------------------------------------------------------------------------
# Figura 2: promedio por criterio
# ---------------------------------------------------------------------------
img = Image.new("RGB", (1400, 810), "white")
d = ImageDraw.Draw(img)
d.text((70, 40), "Promedio por criterio (escala 1 a 5, n = 20)", font=font(40, True), fill=NAVY)

criteria = [
    ("Instalación o acceso", 4.55),
    ("Primera pantalla", 4.20),
    ("Facilidad de tareas", 3.80),
    ("Navegación y búsqueda", 3.95),
    ("Legibilidad", 4.25),
    ("Rapidez y estabilidad", 3.80),
    ("Mensajes de error", 3.25),
    ("Utilidad percibida", 4.30),
    ("Satisfacción general", 4.05),
    ("Accesibilidad", 4.00),
]
bar_x, maxw, y = 470, 760, 118
for name, value in criteria:
    d.text((70, y + 7), name, font=font(24), fill=NAVY)
    w = int(maxw * value / 5)
    d.rounded_rectangle([bar_x, y, bar_x + w, y + 36], radius=8,
                        fill=BLUE if value >= 4 else LIGHT)
    d.text((bar_x + w + 18, y + 3), f"{value:.2f}", font=font(25, True), fill=NAVY)
    y += 64
d.line([bar_x, 100, bar_x, y - 22], fill=(180, 190, 200), width=2)

img.save(OUT / "promedio_criterios.png")
print("Gráficas regeneradas")
