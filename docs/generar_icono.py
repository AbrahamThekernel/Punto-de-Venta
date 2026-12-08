# -*- coding: utf-8 -*-
"""Genera el icono de la app y la gráfica destacada de la ficha de tienda.

Uso: python docs/generar_icono.py   (requiere Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

BASE = Path(__file__).resolve().parent.parent
FONT_BOLD = BASE / "assets/fonts/Roboto-Bold.ttf"
FONT_REG = BASE / "assets/fonts/Roboto-Regular.ttf"

NAVY = (11, 37, 69)
NAVY_LIGHT = (19, 49, 92)
CIAN = (72, 202, 228)
WHITE = (255, 255, 255)
GRAY = (206, 219, 232)

RES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}


def gradient(size):
    w, h = size
    img = Image.new("RGB", (w, h))
    draw = ImageDraw.Draw(img)
    for y in range(h):
        t = y / max(h - 1, 1)
        color = tuple(int(NAVY[i] + (NAVY_LIGHT[i] - NAVY[i]) * t) for i in range(3))
        draw.line([(0, y), (w, y)], fill=color)
    return img


def rounded(img, radius):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, img.size[0] - 1, img.size[1] - 1], radius=radius, fill=255
    )
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    return out


def draw_mark(size=1024, padding=1.0, background=True):
    """Ticket blanco con signo de pesos, sobre fondo azul marino."""
    if background:
        img = gradient((size, size)).convert("RGBA")
    else:
        img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Área útil (para la versión maskable se reduce el contenido).
    s = size * padding
    off = (size - s) / 2
    left, right = off + s * 0.293, off + s * 0.707
    top, bottom = off + s * 0.226, off + s * 0.684

    draw.rounded_rectangle(
        [left, top, right, bottom], radius=s * 0.045, fill=WHITE
    )

    # Borde inferior en zigzag, como un ticket.
    teeth = 7
    step = (right - left) / teeth
    depth = s * 0.033
    points = [(left, bottom - s * 0.02)]
    for i in range(teeth):
        x0 = left + i * step
        points.append((x0 + step / 2, bottom + depth))
        points.append((x0 + step, bottom - s * 0.02))
    points.append((right, bottom - s * 0.05))
    points.append((left, bottom - s * 0.05))
    draw.polygon(points, fill=WHITE)

    # Líneas de texto.
    line_h = s * 0.026
    draw.rounded_rectangle(
        [off + s * 0.35, off + s * 0.305, off + s * 0.65, off + s * 0.305 + line_h],
        radius=line_h / 2,
        fill=GRAY,
    )
    draw.rounded_rectangle(
        [off + s * 0.35, off + s * 0.365, off + s * 0.56, off + s * 0.365 + line_h],
        radius=line_h / 2,
        fill=GRAY,
    )

    # Signo de pesos.
    font = ImageFont.truetype(str(FONT_BOLD), int(s * 0.245))
    text = "$"
    box = draw.textbbox((0, 0), text, font=font)
    tw, th = box[2] - box[0], box[3] - box[1]
    draw.text(
        (off + s * 0.5 - tw / 2 - box[0], off + s * 0.5 - th / 2 - box[1]),
        text,
        font=font,
        fill=CIAN,
    )
    return img


def save(img, path, size):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((size, size), Image.Resampling.LANCZOS).save(path, "PNG")


def feature_graphic():
    w, h = 1024, 500
    img = gradient((w, h)).convert("RGBA")
    draw = ImageDraw.Draw(img)

    icon = draw_mark(360, background=False).resize((300, 300), Image.Resampling.LANCZOS)
    img.alpha_composite(icon, (56, 100))

    title_font = ImageFont.truetype(str(FONT_BOLD), 62)
    sub_font = ImageFont.truetype(str(FONT_REG), 30)
    small_font = ImageFont.truetype(str(FONT_REG), 22)

    draw.text((396, 158), "Punto de Venta", font=title_font, fill=WHITE)
    draw.text(
        (398, 238), "Inventario, ventas y corte de caja", font=sub_font, fill=CIAN
    )
    draw.line([(398, 292), (930, 292)], fill=(72, 202, 228, 120), width=3)
    draw.text(
        (398, 312),
        "Para abarrotes, papelerías y tiendas de conveniencia",
        font=small_font,
        fill=(217, 243, 250),
    )
    return img


def main():
    master = draw_mark(1024)
    for folder, px in RES.items():
        save(master, BASE / "android/app/src/main/res" / folder / "ic_launcher.png", px)

    save(master, BASE / "web/favicon.png", 32)
    save(master, BASE / "web/icons/Icon-192.png", 192)
    save(master, BASE / "web/icons/Icon-512.png", 512)

    maskable = draw_mark(1024, padding=0.78)
    save(maskable, BASE / "web/icons/Icon-maskable-192.png", 192)
    save(maskable, BASE / "web/icons/Icon-maskable-512.png", 512)

    save(master, BASE / "fastlane/metadata/android/en-US/images/icon.png", 512)
    save(master, BASE / "docs/evidencias/icono.png", 512)

    feature_graphic().save(
        BASE / "fastlane/metadata/android/en-US/images/featureGraphic.png", "PNG"
    )
    print("Iconos y gráfica generados.")


if __name__ == "__main__":
    main()
