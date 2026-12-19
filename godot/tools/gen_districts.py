#!/usr/bin/env python3
"""Mapas de los barrios de Paria y fondos de sus lugares (boceto).

Cada barrio es un mapa ilustrado en vista aérea, más ancho que la pantalla
(se recorre de izquierda a derecha). El paseo por el que van los destinos
sigue la curva path_y(x), que el juego repite en src/engine/districts.gd.

    python3 tools/gen_districts.py

Genera assets/art/districts/<barrio>_map.png y <barrio>_<lugar>.png.
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

from gen_placeholders import C

OUT = Path(__file__).resolve().parent.parent / "assets" / "art" / "districts"
W, H = 1280, 360


def hexc(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def dark(c, t=0.25):
    return mix(c, C["ink"], t)


def light(c, t=0.3):
    return mix(c, (255, 255, 255), t)


# --- curvas compartidas con el juego ------------------------------------------

def path_y(x):
    """Centro del paseo marítimo (los destinos van sobre él)."""
    return 178 + 24 * math.sin(x / 170.0)


def coast_y(x):
    """Línea de la orilla: al sur, el mar."""
    y = 286 + 9 * math.sin(x / 90.0) + 5 * math.sin(x / 37.0)
    if x > 1090:  # el cabo del faro entra en el mar
        y += min(40, (x - 1090) * 0.6)
    if 430 < x < 740:  # el puerto: muelle recto
        y = 270
    return y


# --- piezas ---------------------------------------------------------------------

INK = C["ink"]


def building(d, x, y, w, depth, h, roof, wall, rng, windows=True):
    """Edificio en vista aérea oblicua: tejado arriba, fachada debajo."""
    # sombra
    d.rectangle([x + 3, y + depth + h - 1, x + w + 3, y + depth + h + 3], fill=mix(LAND, INK, 0.35))
    # fachada
    d.rectangle([x, y + depth, x + w, y + depth + h], fill=wall, outline=INK)
    d.line([x + 1, y + depth + 1, x + w - 1, y + depth + 1], fill=dark(wall, 0.18))
    if windows and h >= 6:
        for wx in range(x + 3, x + w - 2, 5):
            for wy in range(y + depth + 3, y + depth + h - 2, 5):
                lit = rng.random() < 0.15
                d.rectangle([wx, wy, wx + 1, wy + 1], fill=C["gold"] if lit else dark(wall, 0.45))
    # tejado
    d.rectangle([x, y, x + w, y + depth], fill=roof, outline=INK)
    d.line([x + 1, y + 1, x + w - 1, y + 1], fill=light(roof, 0.35))
    d.line([x + 1, y + 1, x + 1, y + depth - 1], fill=light(roof, 0.2))
    if rng.random() < 0.3 and w > 10:  # chimenea o depósito
        cx = x + rng.randint(3, w - 6)
        d.rectangle([cx, y + 2, cx + 3, y + 5], fill=dark(roof, 0.3), outline=INK)


def palm(d, x, y, s=1.0):
    trunk = C["brown"]
    for i in range(int(12 * s)):
        d.point((x + int(math.sin(i / 4) * 1.5), y - i), fill=trunk)
        d.point((x + 1 + int(math.sin(i / 4) * 1.5), y - i), fill=dark(trunk, 0.2))
    top = (x + 1, y - int(12 * s))
    leaf = C["teal"]
    for ang in range(0, 360, 60):
        a = math.radians(ang)
        for r in range(1, int(8 * s)):
            px = top[0] + int(math.cos(a) * r)
            py = top[1] + int(math.sin(a) * r * 0.6 + (r * r) / 18)
            d.point((px, py), fill=leaf if r < 6 else C["mint"])
            d.point((px, py + 1), fill=dark(leaf, 0.3))


def tree(d, x, y, col=None):
    col = col or C["teal"]
    d.ellipse([x - 5, y - 4, x + 5, y + 4], fill=mix(LAND, INK, 0.3))
    d.ellipse([x - 5, y - 7, x + 5, y + 2], fill=col, outline=INK)
    d.point((x - 2, y - 5), fill=C["mint"])
    d.point((x - 1, y - 5), fill=C["mint"])


def boat(d, x, y, col, sail=False):
    d.polygon([(x, y), (x + 16, y), (x + 13, y + 4), (x + 3, y + 4)], fill=col, outline=INK)
    d.rectangle([x + 5, y - 2, x + 10, y], fill=C["cream"], outline=INK)
    if sail:
        d.line([x + 8, y - 14, x + 8, y], fill=INK)
        d.polygon([(x + 9, y - 13), (x + 9, y - 2), (x + 16, y - 2)], fill=C["cream"], outline=INK)
    # estela
    d.line([x - 8, y + 5, x - 1, y + 5], fill=light(SEA, 0.5))


LAND = hexc("#efe2c4")
ROAD = hexc("#b8aebd")
SAND = hexc("#f4d796")
SEA = hexc("#3f8fd8")
DEEP = hexc("#2a5bb8")


def district_puerto():
    rng = random.Random(12)
    im = Image.new("RGB", (W, H), LAND)
    d = ImageDraw.Draw(im)

    # mar y playa
    for x in range(W):
        cy = int(coast_y(x))
        for y in range(cy, H):
            t = min(1.0, (y - cy) / 70.0)
            d.point((x, y), fill=mix(SEA, DEEP, t))
        beach_top = int(path_y(x)) + 13 if not (430 < x < 740) else cy
        for y in range(beach_top, cy):
            d.point((x, y), fill=mix(hexc("#f6e4b8"), SAND, (y - beach_top) / max(1, cy - beach_top)))
        d.point((x, cy), fill=C["cream"])  # espuma
        d.point((x, cy + 1), fill=light(SEA, 0.45))
    # olas
    for i in range(140):
        x = rng.randint(0, W - 10)
        if coast_y(x) + 8 > H - 6:
            continue
        y = rng.randint(int(coast_y(x)) + 8, H - 4)
        d.line([x, y, x + rng.randint(3, 7), y], fill=light(SEA, 0.35))
    # cabo de rocas del faro
    for i in range(60):
        x = rng.randint(1110, W - 4)
        y = int(coast_y(x)) - rng.randint(2, 40)
        r = rng.randint(3, 7)
        d.ellipse([x - r, y - r // 2, x + r, y + r // 2], fill=C["stone"], outline=INK)

    # calles: cuadrícula al norte del paseo
    cols_x = []
    x = -10
    while x < W:
        cols_x.append(x)
        x += rng.randint(62, 86)
    for cx in cols_x:
        d.rectangle([cx, 0, cx + 7, int(path_y(cx)) - 12], fill=ROAD)
    for ry in (52, 108):
        d.rectangle([0, ry, W, ry + 7], fill=ROAD)

    # manzanas con edificios (de arriba abajo, para que se solapen bien)
    roofs = [C["orange"], C["amber"], C["red"], hexc("#c65b3c"), C["brown"]]
    walls = [C["cream"], C["parchment"], hexc("#f6e9d8"), C["sky"], hexc("#f7c7c0"), hexc("#d9e6f2")]
    bands = [(2, 50), (60, 106), (116, None)]
    for i in range(len(cols_x)):
        x0 = cols_x[i] + 9
        x1 = (cols_x[i + 1] - 2) if i + 1 < len(cols_x) else W
        if x1 - x0 < 14:
            continue
        for top, bottom in bands:
            b = bottom if bottom else int(path_y((x0 + x1) / 2)) - 16
            if b - top < 16:
                continue
            # parque de vez en cuando
            if rng.random() < 0.12:
                d.rectangle([x0, top, x1, b], fill=hexc("#9fd59a"), outline=INK)
                for k in range(5):
                    tree(d, rng.randint(x0 + 6, max(x0 + 7, x1 - 6)), rng.randint(top + 8, max(top + 9, b - 4)))
                continue
            y = top
            while y < b - 12:
                x = x0
                hrow = rng.randint(12, 20)
                while x < x1 - 8:
                    w = rng.randint(12, 26)
                    w = min(w, x1 - x)
                    depth = min(rng.randint(6, 10), b - y - 6)
                    h = min(rng.randint(5, 12), b - y - depth)
                    if depth >= 4 and h >= 3:
                        building(d, x, y, w - 1, depth, h, rng.choice(roofs), rng.choice(walls), rng)
                    x += w + 1
                y += hrow + 4

    # el paseo marítimo
    for x in range(W):
        py = int(path_y(x))
        d.line([x, py - 11, x, py + 11], fill=hexc("#e9d6b0"))
        d.point((x, py - 12), fill=INK)
        d.point((x, py + 12), fill=INK)
        if (x // 6) % 2 == 0:
            d.point((x, py), fill=hexc("#d8c094"))
    # casetas y chiringuitos entre el paseo y la playa
    for x in range(20, W - 160, 46):
        if 420 < x < 750:
            continue
        top = int(path_y(x)) + 16
        bot = int(coast_y(x)) - 18
        if bot - top > 14 and rng.random() < 0.7:
            building(d, x, top, rng.randint(14, 22), 6, 5, rng.choice([C["magenta"], C["teal"], C["orange"], C["blue"]]),
                     C["cream"], rng, windows=False)
    for x in range(10, W - 140, 23):
        if 420 < x < 750:
            continue
        palm(d, x + rng.randint(-3, 3), int(path_y(x)) + 26, 1.0)

    # el puerto: muelles, contenedores y grúas
    d.rectangle([430, int(path_y(585)) + 13, 740, 270], fill=hexc("#cbc3b5"))
    for px in (450, 540, 630, 700):
        d.rectangle([px, 270, px + 16, 330], fill=hexc("#cbc3b5"), outline=INK)
        for k in range(272, 330, 6):
            d.line([px + 1, k, px + 15, k], fill=hexc("#b4ab9c"))
    cont = [C["red"], C["blue"], C["teal"], C["orange"], C["gold"]]
    for k in range(18):
        cx = 440 + (k % 9) * 32
        cy = 226 + (k // 9) * 16
        building(d, cx, cy, 26, 4, 5, rng.choice(cont), dark(rng.choice(cont), 0.1), rng, windows=False)
    for gx in (500, 600, 690):  # grúas
        d.line([gx, 262, gx, 205], fill=C["orange"], width=3)
        d.line([gx - 10, 207, gx + 34, 207], fill=C["orange"], width=3)
        d.line([gx + 28, 207, gx + 28, 230], fill=INK)
        d.rectangle([gx + 25, 230, gx + 31, 234], fill=C["gold"], outline=INK)
        d.line([gx - 1, 262, gx - 1, 205], fill=INK)
    # barcos
    for bx, by, col, sail in [(470, 300, C["red"], False), (560, 318, C["cream"], True), (655, 302, C["blue"], False),
                              (180, 320, C["cream"], True), (860, 318, C["magenta"], True), (990, 336, C["teal"], False),
                              (330, 340, C["cream"], True)]:
        boat(d, bx, by, col, sail)

    # el faro, en la punta del cabo
    fx, fy = 1222, 214
    d.ellipse([fx - 22, fy + 6, fx + 22, fy + 26], fill=C["stone"], outline=INK)
    for k in range(0, 52):
        y = fy - k
        wdt = 8 - k // 12
        col = C["red"] if (k // 9) % 2 == 0 else C["cream"]
        d.line([fx - wdt, y, fx + wdt, y], fill=col)
        d.point((fx - wdt - 1, y), fill=INK)
        d.point((fx + wdt + 1, y), fill=INK)
    d.rectangle([fx - 6, fy - 62, fx + 6, fy - 52], fill=C["gold"], outline=INK)
    d.polygon([(fx - 8, fy - 62), (fx + 8, fy - 62), (fx, fy - 72)], fill=C["red"], outline=INK)
    for k in range(1, 5):  # haz de luz
        d.line([fx + 7, fy - 57, fx + 7 + 22 * k, fy - 57 - 4 * k], fill=C["cream"])

    # estación de autobuses (inicio)
    building(d, 20, int(path_y(40)) - 46, 46, 10, 12, C["teal"], C["cream"], rng)
    return im


def backdrop_bazar():
    """La tienda del barrio: el bazar del puerto con sus toldos."""
    rng = random.Random(3)
    im = Image.new("RGB", (640, 360), hexc("#2b1a3d"))
    d = ImageDraw.Draw(im)
    # cielo de tarde y calle
    for y in range(0, 200):
        d.line([0, y, 640, y], fill=mix(hexc("#f2a65a"), hexc("#7a3d6e"), y / 200))
    d.rectangle([0, 270, 640, 360], fill=hexc("#8f7d8c"))
    for x in range(0, 640, 32):
        d.line([x, 270, x - 60, 360], fill=hexc("#7b6a79"))
    # fachadas
    fronts = [(0, 60, 150), (150, 40, 190), (340, 70, 140), (480, 50, 160)]
    cols = [hexc("#f7e3c4"), hexc("#e8b48c"), hexc("#f5d0c8"), hexc("#d9e6f2")]
    for (x, top, w), col in zip(fronts, cols):
        d.rectangle([x, top, x + w, 270], fill=col, outline=INK)
        for wx in range(x + 14, x + w - 20, 34):
            for wy in range(top + 16, 170, 40):
                d.rectangle([wx, wy, wx + 16, wy + 22], fill=hexc("#3b2c55"), outline=INK)
                d.rectangle([wx - 2, wy + 22, wx + 18, wy + 25], fill=dark(col, 0.25), outline=INK)
    # toldos a rayas y puestos
    stripes = [(C["red"], C["cream"]), (C["teal"], C["cream"]), (C["orange"], C["cream"]), (C["blue"], C["cream"])]
    for k, (x, top, w) in enumerate(fronts):
        a, b = stripes[k]
        y = 182
        for sx in range(x + 6, x + w - 6, 10):
            d.polygon([(sx, y), (sx + 10, y), (sx + 13, y + 26), (sx + 3, y + 26)], fill=a if (sx // 10) % 2 else b, outline=INK)
        for sx in range(x + 6, x + w - 6, 10):  # festón
            d.pieslice([sx + 3, y + 21, sx + 13, y + 31], 0, 180, fill=a, outline=INK)
        # mostrador con cajas
        d.rectangle([x + 10, 236, x + w - 10, 270], fill=C["brown"], outline=INK)
        for bx in range(x + 14, x + w - 24, 22):
            fruit = rng.choice([C["red"], C["gold"], C["orange"], C["mint"], C["magenta"]])
            d.rectangle([bx, 226, bx + 18, 240], fill=hexc("#b07a4f"), outline=INK)
            for fx in range(bx + 3, bx + 16, 4):
                d.ellipse([fx - 2, 222, fx + 2, 227], fill=fruit, outline=INK)
    # farolillos
    d.line([0, 30, 640, 50], fill=INK)
    for x in range(20, 640, 48):
        y = 30 + x * 20 // 640
        col = rng.choice([C["gold"], C["pink"], C["mint"], C["cyan"]])
        d.line([x, y, x, y + 6], fill=INK)
        d.ellipse([x - 5, y + 6, x + 5, y + 18], fill=col, outline=INK)
        d.point((x - 2, y + 9), fill=C["cream"])
    return im


def backdrop_callejon():
    """Los eventos: el callejón de las redes, con punto de fuga al centro."""
    rng = random.Random(5)
    im = Image.new("RGB", (640, 360), hexc("#1e1630"))
    d = ImageDraw.Draw(im)
    vx, vy = 320, 150
    # cielo al fondo
    d.rectangle([250, 0, 390, 150], fill=hexc("#5a7bc4"))
    for y in range(0, 150, 2):
        d.line([250, y, 390, y], fill=mix(hexc("#8fb4e8"), hexc("#f0b37e"), y / 150))
    # paredes en perspectiva
    left = [(0, 0), (250, 40), (250, 230), (0, 360)]
    right = [(640, 0), (390, 40), (390, 230), (640, 360)]
    d.polygon(left, fill=hexc("#c9a98a"), outline=INK)
    d.polygon(right, fill=hexc("#a98fa6"), outline=INK)
    d.polygon([(0, 360), (250, 230), (390, 230), (640, 360)], fill=hexc("#6d6170"), outline=INK)
    for k in range(1, 9):  # adoquines
        t = k / 9
        y = int(230 + 130 * t * t)
        d.line([int(250 - 250 * t * t), y, int(390 + 250 * t * t), y], fill=hexc("#5c5161"))
    # ventanas y puertas
    for side in (0, 1):
        for k, t in enumerate((0.15, 0.4, 0.62, 0.8)):
            x = int(250 * t) if side == 0 else int(640 - 250 * t)
            hgt = int(60 * (1 - t) + 18)
            wid = int(36 * (1 - t) + 10)
            top = int(40 * t + 60 * (1 - t))
            x0 = x - (wid if side == 1 else 0)
            col = hexc("#3b2c55") if rng.random() < 0.6 else C["gold"]
            d.rectangle([x0, top, x0 + wid, top + hgt // 2], fill=col, outline=INK)
            d.rectangle([x0, top + hgt + 30, x0 + wid, top + hgt * 2 + 30], fill=hexc("#5a3a2a"), outline=INK)
    # redes colgadas y ropa tendida
    for k in range(3):
        y = 70 + k * 40
        x0, x1 = int(250 * (y / 360)), int(640 - 250 * (y / 360))
        x0, x1 = 30 + k * 60, 610 - k * 60
        pts = [(x, y + int(16 * math.sin((x - x0) / (x1 - x0) * math.pi))) for x in range(x0, x1, 6)]
        d.line(pts, fill=INK)
        for (x, yy) in pts[2:-2:3]:
            col = rng.choice([C["red"], C["cream"], C["teal"], C["gold"], C["pink"]])
            d.rectangle([x, yy, x + 8, yy + 11], fill=col, outline=INK)
    for x in range(40, 200, 6):  # red de pesca a la izquierda
        d.line([x, 200 + (x % 12), x + 10, 260], fill=hexc("#6b8f8a"))
    # farola
    d.line([520, 120, 560, 120], fill=INK, width=2)
    d.rectangle([548, 120, 560, 134], fill=C["gold"], outline=INK)
    return im


def portrait(kind):
    """Retrato de rival 48x48 (boceto: el arte final será a mano)."""
    S = 48
    bg = {"lola": C["pink"], "brea": C["cyan"], "nico": C["gold"], "sirena": C["teal"]}[kind]
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], fill=dark(bg, 0.35), outline=INK)
    for k in range(0, S, 4):  # rayas de fondo
        d.line([k, 1, k - 20, S - 2], fill=dark(bg, 0.25))
    skin = C["skin"] if kind != "nico" else hexc("#d99a6c")
    hair = {"lola": C["brown"], "brea": C["cream"], "nico": INK, "sirena": C["teal"]}[kind]
    # pelo largo detrás
    if kind == "sirena":
        d.ellipse([8, 10, 40, 50], fill=hair, outline=INK)
        for k in range(10, 46, 6):
            d.arc([4, k, 16, k + 8], 90, 270, fill=C["mint"])
            d.arc([32, k, 44, k + 8], 270, 90, fill=C["mint"])
    # cuerpo
    body = {"lola": C["teal"], "brea": C["navy"], "nico": C["red"], "sirena": C["violet"]}[kind]
    d.rounded_rectangle([8, 38, 40, 52], 5, fill=body, outline=INK)
    d.rectangle([20, 34, 28, 40], fill=skin, outline=INK)
    # cara
    d.ellipse([13, 12, 35, 37], fill=skin, outline=INK)
    d.point((15, 22), fill=light(skin, 0.4))
    # ojos
    if kind == "nico":
        d.rectangle([15, 21, 33, 25], fill=INK)
        d.line([16, 22, 19, 22], fill=C["cyan"])
        d.line([27, 22, 30, 22], fill=C["cyan"])
    else:
        eye = C["blue"] if kind == "sirena" else INK
        for ex in (19, 28):
            d.rectangle([ex - 1, 22, ex + 1, 25], fill=C["cream"])
            d.rectangle([ex, 23, ex + 1, 25], fill=eye)
        if kind == "lola":  # ojos de despiste
            d.line([17, 20, 21, 19], fill=INK)
            d.line([26, 19, 30, 21], fill=INK)
        if kind == "sirena":
            d.line([17, 21, 21, 20], fill=INK)
            d.line([26, 20, 30, 21], fill=INK)
            d.point((31, 21), fill=INK)
    # mejillas y boca
    d.point((17, 29), fill=C["pink"])
    d.point((30, 29), fill=C["pink"])
    if kind == "brea":
        d.chord([14, 26, 34, 42], 0, 180, fill=C["cream"], outline=INK)  # barba
        d.line([21, 30, 27, 30], fill=INK)
        d.line([28, 31, 34, 31], fill=C["brown"], width=2)  # pipa
        d.rectangle([33, 28, 36, 31], fill=C["brown"], outline=INK)
    elif kind == "nico":
        d.line([20, 29, 28, 29], fill=INK, width=2)  # bigote
        d.arc([20, 29, 28, 34], 20, 160, fill=INK)
        d.arc([16, 38, 32, 46], 20, 160, fill=C["gold"], width=2)  # cadena
    elif kind == "lola":
        d.ellipse([21, 30, 26, 34], fill=C["maroon"], outline=INK)  # boca abierta
    else:
        d.arc([20, 28, 28, 33], 20, 160, fill=C["maroon"])  # sonrisa de lado
    # pelo y sombreros
    if kind == "lola":
        d.chord([11, 6, 37, 26], 180, 360, fill=C["pink"], outline=INK)  # pañuelo
        for k in range(14, 36, 5):
            d.point((k, 12), fill=C["cream"])
        d.polygon([(34, 16), (42, 12), (40, 22)], fill=C["pink"], outline=INK)
        d.ellipse([12, 28, 15, 32], fill=C["gold"], outline=INK)  # pendiente
        d.rectangle([14, 17, 20, 20], fill=hair)
    elif kind == "brea":
        d.rectangle([10, 10, 38, 17], fill=C["navy"], outline=INK)  # gorra
        d.rectangle([8, 16, 40, 19], fill=INK)
        d.ellipse([21, 11, 27, 16], fill=C["gold"], outline=INK)
        d.rectangle([12, 19, 15, 24], fill=hair, outline=INK)
        d.rectangle([33, 19, 36, 24], fill=hair, outline=INK)
    elif kind == "nico":
        d.chord([12, 6, 36, 26], 180, 360, fill=hair, outline=INK)
        d.polygon([(14, 15), (30, 9), (37, 16)], fill=hair, outline=INK)  # tupé
        d.line([18, 12, 30, 10], fill=C["dusk"])
    else:
        d.chord([11, 8, 37, 28], 180, 360, fill=hair, outline=INK)
        d.polygon([(12, 18), (20, 14), (14, 26)], fill=hair)
        d.ellipse([33, 28, 37, 32], fill=C["pink"], outline=INK)  # concha
        d.point((24, 9), fill=C["gold"])
    return im



# --- piezas comunes de los barrios ---------------------------------------------

def draw_path(d, fill, edge, dash=None, width=11):
    """El camino por el que van los destinos (misma curva en el juego)."""
    for x in range(W):
        py = int(path_y(x))
        d.line([x, py - width, x, py + width], fill=fill)
        d.point((x, py - width - 1), fill=edge)
        d.point((x, py + width + 1), fill=edge)
        if dash and (x // 8) % 2 == 0:
            d.point((x, py), fill=dash)


def blocks(d, rng, x0, x1, top, bottom, roofs, walls, depth=(6, 10), height=(5, 12), gap=1, row_gap=4):
    """Rellena una manzana con edificios en vista oblicua."""
    y = top
    while y < bottom - 12:
        x = x0
        hrow = rng.randint(12, 20)
        while x < x1 - 8:
            w = min(rng.randint(12, 26), x1 - x)
            dp = min(rng.randint(*depth), bottom - y - 6)
            h = min(rng.randint(*height), bottom - y - dp)
            if dp >= 4 and h >= 3:
                building(d, x, y, w - 1, dp, h, rng.choice(roofs), rng.choice(walls), rng)
            x += w + gap
        y += hrow + row_gap


def street_grid(d, rng, road, xs_step=(62, 86), rows=(52, 108), road_w=7):
    cols_x = []
    x = -10
    while x < W:
        cols_x.append(x)
        x += rng.randint(*xs_step)
    for cx in cols_x:
        d.rectangle([cx, 0, cx + road_w, H], fill=road)
    for ry in rows:
        d.rectangle([0, ry, W, ry + road_w], fill=road)
    return cols_x


def fountain(d, x, y):
    d.ellipse([x - 10, y - 6, x + 10, y + 6], fill=C["stone"], outline=INK)
    d.ellipse([x - 7, y - 4, x + 7, y + 4], fill=C["cyan"], outline=INK)
    d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=C["cream"])


def lamp(d, x, y, col=None):
    d.line([x, y, x, y - 8], fill=INK)
    d.rectangle([x - 1, y - 10, x + 1, y - 8], fill=col or C["gold"])


# --- El Casco Viejo: callejuelas, plazas, el río y la catedral -------------------

def district_casco():
    rng = random.Random(21)
    land = hexc("#e6d3b0")
    im = Image.new("RGB", (W, H), land)
    d = ImageDraw.Draw(im)
    stone_road = hexc("#c9b89a")
    roofs = [C["orange"], hexc("#b5532f"), C["amber"], hexc("#a0442a"), C["brown"]]
    walls = [C["cream"], C["parchment"], hexc("#f0d9a8"), hexc("#e8c48c"), hexc("#f6e0c8")]
    # callejuelas irregulares
    cols_x = []
    x = -10
    while x < W:
        cols_x.append(x)
        x += rng.randint(48, 70)
    for cx in cols_x:
        off = rng.randint(-6, 6)
        d.polygon([(cx, 0), (cx + 6, 0), (cx + 6 + off, H), (cx + off, H)], fill=stone_road)
    for ry in (40, 96, 250, 300):
        pts = [(x, ry + int(4 * math.sin(x / 40.0 + ry))) for x in range(0, W + 8, 8)]
        d.line(pts, fill=stone_road, width=6)
    # el río cruza de arriba abajo con dos puentes
    for y in range(H):
        cx = 380 + int(30 * math.sin(y / 60.0))
        d.line([cx - 18, y, cx + 18, y], fill=hexc("#4f88c9"))
        d.point((cx - 19, y), fill=hexc("#7a6a52"))
        d.point((cx + 19, y), fill=hexc("#7a6a52"))
        if y % 9 == 0:
            d.line([cx - 6, y, cx + 2, y], fill=hexc("#8fc0ec"))
    # manzanas apretadas (por encima y por debajo del camino)
    for i in range(len(cols_x) - 1):
        x0, x1 = cols_x[i] + 8, cols_x[i + 1] - 1
        if abs((x0 + x1) / 2 - 380) < 40:
            continue
        mid = int(path_y((x0 + x1) / 2))
        if rng.random() < 0.13:  # plaza con fuente
            d.rectangle([x0, mid - 70, x1, mid - 18], fill=hexc("#ead9b9"), outline=INK)
            fountain(d, (x0 + x1) // 2, mid - 44)
            for k in range(4):
                tree(d, rng.randint(x0 + 6, x1 - 6), rng.choice([mid - 62, mid - 26]), hexc("#6fa86a"))
        else:
            blocks(d, rng, x0, x1, 4, mid - 16, roofs, walls, depth=(7, 12), height=(4, 9), gap=0, row_gap=2)
        blocks(d, rng, x0, x1, mid + 16, H, roofs, walls, depth=(7, 12), height=(4, 9), gap=0, row_gap=2)
    # el camino: empedrado
    draw_path(d, hexc("#d8c9a8"), INK, dash=hexc("#bfae8c"))
    for x in range(0, W, 5):
        py = int(path_y(x))
        d.point((x, py - 6 + (x % 3)), fill=hexc("#c3b08d"))
        d.point((x + 2, py + 5 - (x % 3)), fill=hexc("#c3b08d"))
    # puentes sobre el río
    for y0 in (int(path_y(380)) - 10,):
        cx = 380 + int(30 * math.sin(y0 / 60.0))
        d.rectangle([cx - 24, y0 - 2, cx + 24, y0 + 22], fill=hexc("#b9a27c"), outline=INK)
        for k in range(cx - 22, cx + 24, 6):
            d.point((k, y0), fill=INK)
            d.point((k, y0 + 20), fill=INK)
    for x in range(10, W - 120, 30):
        lamp(d, x, int(path_y(x)) - 13)
    # la catedral al final del camino
    cx, cy = 1218, 150
    d.rectangle([cx - 40, cy - 20, cx + 40, cy + 40], fill=hexc("#d8c7a0"), outline=INK)
    d.polygon([(cx - 44, cy - 20), (cx, cy - 46), (cx + 44, cy - 20)], fill=hexc("#8a5a3c"), outline=INK)
    for tx in (cx - 34, cx + 26):
        d.rectangle([tx, cy - 70, tx + 10, cy + 40], fill=hexc("#e4d5b0"), outline=INK)
        d.polygon([(tx - 2, cy - 70), (tx + 5, cy - 92), (tx + 12, cy - 70)], fill=hexc("#5c7a8a"), outline=INK)
        d.rectangle([tx + 3, cy - 60, tx + 7, cy - 52], fill=INK)
    d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=C["violet"], outline=INK)  # rosetón
    d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=C["gold"])
    d.rectangle([cx - 8, cy + 20, cx + 8, cy + 40], fill=hexc("#5a3a2a"), outline=INK)
    # mercado de abastos (tejado de hierro)
    building(d, 150, 230, 70, 14, 12, hexc("#6e8a8f"), hexc("#d9c9a8"), rng)
    return im


# --- El Centro: avenidas, parque, rotonda y la estación ---------------------------

def district_centro():
    rng = random.Random(31)
    land = hexc("#d6d2cc")
    im = Image.new("RGB", (W, H), land)
    d = ImageDraw.Draw(im)
    asphalt = hexc("#8f8a96")
    cols_x = street_grid(d, rng, asphalt, xs_step=(80, 104), rows=(48, 112, 262, 318), road_w=10)
    for cx in cols_x:  # pasos de cebra
        for ry in (48, 112, 262):
            for k in range(0, 10, 3):
                d.line([cx, ry - 3 + k, cx + 10, ry - 3 + k], fill=C["cream"]) if False else None
    roofs = [hexc("#c4c0bd"), hexc("#a9a4b0"), hexc("#d9d4c8"), hexc("#b78f6a"), C["stone"]]
    walls = [hexc("#f2ede4"), hexc("#d9e6f2"), hexc("#efe2c4"), hexc("#e6d0d8"), hexc("#cfd8dc")]
    park_done = False
    for i in range(len(cols_x) - 1):
        x0, x1 = cols_x[i] + 11, cols_x[i + 1] - 1
        mid = int(path_y((x0 + x1) / 2))
        for top, bottom in ((0, 46), (58, 110), (122, mid - 18), (mid + 18, 260), (272, 316), (328, H)):
            if bottom - top < 14:
                continue
            if not park_done and 300 < x0 < 700 and top == 58:
                d.rectangle([x0, top, cols_x[i + 2] - 1 if i + 2 < len(cols_x) else x1, bottom + 50], fill=hexc("#8fcf87"), outline=INK)
                d.ellipse([x0 + 20, top + 14, x0 + 70, top + 40], fill=hexc("#5aa6e0"), outline=INK)  # estanque
                for k in range(14):
                    tree(d, rng.randint(x0 + 4, x0 + 150), rng.randint(top + 6, bottom + 44), hexc("#3f9a6a"))
                park_done = True
                continue
            if park_done and top in (58, 122) and 300 < x0 < 700 + 120 and x0 < cols_x[min(i, len(cols_x) - 1)] + 200 and False:
                continue
            blocks(d, rng, x0, x1, top + 2, bottom, roofs, walls, depth=(8, 14), height=(10, 20))
    # la gran avenida (el camino): asfalto con líneas
    draw_path(d, hexc("#6f6a78"), INK, dash=C["gold"], width=12)
    for x in range(0, W, 16):  # aceras y farolas
        py = int(path_y(x))
        d.point((x, py - 14), fill=C["cream"])
        d.point((x, py + 14), fill=C["cream"])
    for x in range(20, W - 140, 40):
        lamp(d, x, int(path_y(x)) - 15, C["cream"])
        tree(d, x + 20, int(path_y(x + 20)) + 22, hexc("#3f9a6a"))
    # rotonda con monumento
    rx, ry = 640, int(path_y(640))
    d.ellipse([rx - 26, ry - 16, rx + 26, ry + 16], fill=hexc("#6f6a78"), outline=INK)
    d.ellipse([rx - 14, ry - 9, rx + 14, ry + 9], fill=hexc("#8fcf87"), outline=INK)
    d.rectangle([rx - 2, ry - 22, rx + 2, ry], fill=C["stone"], outline=INK)
    d.ellipse([rx - 4, ry - 28, rx + 4, ry - 20], fill=C["gold"], outline=INK)
    # bocas de metro
    for mx in (250, 880):
        my = int(path_y(mx)) + 20
        d.rectangle([mx, my, mx + 12, my + 8], fill=C["red"], outline=INK)
        d.text((mx + 3, my), "M", fill=C["cream"])
    # la estación central al final
    sx, sy = 1170, 92
    d.rectangle([sx - 30, sy, sx + 100, sy + 80], fill=hexc("#cfd8dc"), outline=INK)
    d.chord([sx - 30, sy - 40, sx + 100, sy + 40], 180, 360, fill=hexc("#9fc6e0"), outline=INK)
    for k in range(sx - 26, sx + 100, 10):
        d.line([k, sy - 30, k, sy], fill=hexc("#6f9ab8"))
    d.rectangle([sx + 30, sy + 4, sx + 42, sy + 16], fill=C["cream"], outline=INK)  # reloj
    d.line([sx + 36, sy + 10, sx + 36, sy + 6], fill=INK)
    d.line([sx + 36, sy + 10, sx + 39, sy + 10], fill=INK)
    for k in range(sx - 20, sx + 96, 14):
        d.rectangle([k, sy + 40, k + 8, sy + 78], fill=hexc("#4a6b8a"), outline=INK)
    return im


# --- Los Rascacielos: torres de cristal y la Torre Paria -------------------------

def district_torres():
    rng = random.Random(41)
    land = hexc("#c9ccd6")
    im = Image.new("RGB", (W, H), land)
    d = ImageDraw.Draw(im)
    road = hexc("#7d7a8c")
    cols_x = street_grid(d, rng, road, xs_step=(90, 120), rows=(300,), road_w=10)
    glass = [hexc("#6fa8d6"), hexc("#8fc6e8"), hexc("#5a86b8"), hexc("#a6d8e8"), hexc("#7aa0c8")]
    concrete = [hexc("#d9dde6"), hexc("#b8bccb"), hexc("#e8e4dc")]
    def tower(x, base, w, hgt, col, roof):
        # sombra larga
        d.polygon([(x + w, base), (x + w + hgt // 3, base - 4), (x + w + hgt // 3, base + 6), (x + w, base + 8)], fill=mix(land, INK, 0.3))
        d.rectangle([x, base - hgt, x + w, base], fill=col, outline=INK)
        for wy in range(base - hgt + 4, base - 2, 5):
            d.line([x + 2, wy, x + w - 2, wy], fill=dark(col, 0.2))
            if rng.random() < 0.2:
                d.line([x + 2 + rng.randint(0, max(1, w - 8)), wy, x + 6 + rng.randint(0, max(1, w - 8)), wy], fill=C["gold"])
        d.line([x + 2, base - hgt + 2, x + 2, base - 2], fill=light(col, 0.5))
        d.rectangle([x - 1, base - hgt - 4, x + w + 1, base - hgt], fill=roof, outline=INK)
    for i in range(len(cols_x) - 1):
        x0, x1 = cols_x[i] + 11, cols_x[i + 1] - 1
        mid = int(path_y((x0 + x1) / 2))
        # norte: torres altas apoyadas en la acera del paseo
        x = x0
        while x < x1 - 14:
            w = rng.randint(16, 30)
            w = min(w, x1 - x)
            tower(x, mid - 18 - rng.randint(0, 40), w - 2, rng.randint(50, 110), rng.choice(glass), rng.choice(concrete))
            x += w + 2
        # sur: bloques bajos y plazas
        if rng.random() < 0.3:
            d.rectangle([x0, mid + 18, x1, 296], fill=hexc("#b4d6a8"), outline=INK)
            fountain(d, (x0 + x1) // 2, (mid + 296) // 2)
        else:
            blocks(d, rng, x0, x1, mid + 20, 296, concrete, glass, depth=(8, 14), height=(10, 18))
    # pasarela elevada (el camino)
    draw_path(d, hexc("#e8e4f0"), INK, dash=C["cyan"], width=10)
    for x in range(0, W, 24):
        py = int(path_y(x))
        d.rectangle([x, py + 11, x + 3, py + 18], fill=hexc("#9a96a8"), outline=INK)  # pilares
    # helipuerto y la Torre Paria
    tx, base = 1196, 250
    d.polygon([(tx + 40, base), (tx + 110, base - 10), (tx + 110, base + 8), (tx + 40, base + 10)], fill=mix(land, INK, 0.35))
    d.rectangle([tx, base - 230, tx + 40, base], fill=hexc("#3d5ad6"), outline=INK)
    for wy in range(base - 226, base - 2, 4):
        d.line([tx + 2, wy, tx + 38, wy], fill=hexc("#2f47a8"))
        if rng.random() < 0.3:
            d.line([tx + 4, wy, tx + 12, wy], fill=C["gold"])
    d.line([tx + 3, base - 228, tx + 3, base - 2], fill=C["cyan"])
    d.polygon([(tx - 2, base - 230), (tx + 20, base - 256), (tx + 42, base - 230)], fill=hexc("#6fd6ff"), outline=INK)
    d.line([tx + 20, base - 256, tx + 20, base - 280], fill=INK)
    d.ellipse([tx + 18, base - 284, tx + 22, base - 280], fill=C["red"])
    return im


# --- La Feria: casetas, montaña rusa, tiovivo y la noria --------------------------

def district_feria():
    rng = random.Random(51)
    grass = hexc("#7cc46e")
    im = Image.new("RGB", (W, H), grass)
    d = ImageDraw.Draw(im)
    for k in range(600):  # textura de césped
        x, y = rng.randint(0, W - 1), rng.randint(0, H - 1)
        d.point((x, y), fill=hexc("#6ab05e"))
    sand = hexc("#e6cf9a")
    for ry in (60, 290):
        pts = [(x, ry + int(10 * math.sin(x / 70.0))) for x in range(0, W + 8, 8)]
        d.line(pts, fill=sand, width=14)
    for cx in range(80, W, 160):
        d.line([(cx, 0), (cx + 20, H)], fill=sand, width=10)
    # casetas a rayas
    stripes = [(C["red"], C["cream"]), (C["blue"], C["cream"]), (C["magenta"], C["gold"]), (C["teal"], C["cream"]), (C["orange"], C["cream"])]
    def booth(x, y, w=26):
        a, b = rng.choice(stripes)
        d.rectangle([x, y + 8, x + w, y + 20], fill=C["cream"], outline=INK)
        for k in range(0, w, 4):
            d.polygon([(x + k, y), (x + k + 4, y), (x + k + 4, y + 9), (x + k, y + 9)], fill=a if (k // 4) % 2 == 0 else b)
        d.rectangle([x, y, x + w, y + 9], outline=INK)
        d.rectangle([x + 4, y + 12, x + w - 4, y + 18], fill=dark(a, 0.4))
    for x in range(10, W - 140, 34):
        top = int(path_y(x))
        if rng.random() < 0.8:
            booth(x, top - 44)
        if rng.random() < 0.7:
            booth(x + 6, top + 18)
    # montaña rusa (arriba)
    pts = [(x, 30 + int(18 * math.sin(x / 45.0)) + int(10 * math.sin(x / 17.0))) for x in range(120, 560, 3)]
    for (x, y) in pts[::6]:
        d.line([x, y, x, 120], fill=hexc("#8a5a3c"))
    d.line(pts, fill=C["red"], width=3)
    d.line([(x, y - 2) for (x, y) in pts], fill=INK)
    for k in range(3):
        x, y = pts[40 + k * 4]
        d.rectangle([x - 3, y - 6, x + 3, y - 2], fill=C["gold"], outline=INK)
    # tiovivo
    cx, cy = 760, 80
    d.ellipse([cx - 30, cy - 12, cx + 30, cy + 16], fill=C["pink"], outline=INK)
    d.polygon([(cx - 34, cy - 4), (cx, cy - 34), (cx + 34, cy - 4)], fill=C["magenta"], outline=INK)
    for k in range(-24, 28, 12):
        d.line([cx + k, cy - 6, cx + k, cy + 10], fill=C["gold"])
        d.rectangle([cx + k - 3, cy + 2, cx + k + 3, cy + 6], fill=C["cream"], outline=INK)
    # el camino: paseo de tierra con guirnaldas
    draw_path(d, sand, INK, dash=hexc("#d4b97e"), width=12)
    for x in range(0, W - 100, 6):
        py = int(path_y(x)) - 18 + int(3 * math.sin(x / 6.0))
        d.point((x, py), fill=rng.choice([C["gold"], C["pink"], C["cyan"], C["mint"]]))
    # algodón de azúcar y globos
    for k in range(20):
        x = rng.randint(0, W - 160)
        y = rng.randint(100, 330)
        col = rng.choice([C["red"], C["gold"], C["cyan"], C["pink"]])
        d.ellipse([x, y, x + 5, y + 6], fill=col, outline=INK)
        d.line([x + 2, y + 6, x + 2, y + 12], fill=INK)
    # la noria al final
    nx, ny, r = 1200, 150, 70
    d.polygon([(nx - 40, ny + r + 30), (nx, ny), (nx + 40, ny + r + 30)], outline=INK, fill=None)
    d.line([nx - 40, ny + r + 30, nx, ny], fill=C["stone"], width=3)
    d.line([nx + 40, ny + r + 30, nx, ny], fill=C["stone"], width=3)
    d.ellipse([nx - r, ny - r, nx + r, ny + r], outline=C["cream"], width=3)
    d.ellipse([nx - r + 2, ny - r + 2, nx + r - 2, ny + r - 2], outline=INK)
    for k in range(12):
        a = k * math.pi / 6
        ex, ey = nx + int(math.cos(a) * r), ny + int(math.sin(a) * r)
        d.line([nx, ny, ex, ey], fill=C["cream"])
        col = [C["red"], C["gold"], C["cyan"], C["mint"], C["pink"], C["orange"]][k % 6]
        d.rectangle([ex - 5, ey, ex + 5, ey + 8], fill=col, outline=INK)
    d.ellipse([nx - 6, ny - 6, nx + 6, ny + 6], fill=C["gold"], outline=INK)
    return im


# --- Fondos de los lugares ---------------------------------------------------------

def _sky(d, top, low, h=200):
    for y in range(0, h):
        d.line([0, y, 640, y], fill=mix(top, low, y / h))


def _floor(d, col, line, y0=270):
    d.rectangle([0, y0, 640, 360], fill=col)
    for x in range(-200, 840, 40):
        d.line([320 + (x - 320) // 4, y0, x, 360], fill=line)


def backdrop_ultramarinos():
    rng = random.Random(61)
    im = Image.new("RGB", (640, 360), hexc("#3a2418"))
    d = ImageDraw.Draw(im)
    # interior de madera con estanterías
    d.rectangle([0, 0, 640, 270], fill=hexc("#6b4428"))
    for x in range(0, 640, 24):
        d.line([x, 0, x, 270], fill=hexc("#5c3a22"))
    for sy in (40, 100, 160):
        d.rectangle([20, sy + 40, 620, sy + 46], fill=hexc("#8a5a34"), outline=INK)
        x = 28
        while x < 610:
            kind = rng.random()
            col = rng.choice([C["red"], C["gold"], C["mint"], C["cream"], C["orange"], C["blue"], C["pink"]])
            if kind < 0.4:  # tarro
                d.rectangle([x, sy + 22, x + 12, sy + 40], fill=light(col, 0.4), outline=INK)
                d.rectangle([x - 1, sy + 18, x + 13, sy + 22], fill=C["stone"], outline=INK)
                d.rectangle([x + 2, sy + 28, x + 10, sy + 34], fill=C["cream"])
                x += 16
            elif kind < 0.75:  # lata
                d.rectangle([x, sy + 26, x + 9, sy + 40], fill=col, outline=INK)
                d.line([x + 1, sy + 31, x + 8, sy + 31], fill=C["cream"])
                x += 12
            else:  # botella
                d.rectangle([x + 2, sy + 14, x + 5, sy + 22], fill=hexc("#2f7a4a"), outline=INK)
                d.rectangle([x, sy + 22, x + 7, sy + 40], fill=hexc("#2f7a4a"), outline=INK)
                d.rectangle([x + 1, sy + 28, x + 6, sy + 33], fill=C["cream"])
                x += 11
    # jamones colgados
    for x in range(60, 600, 90):
        d.line([x, 0, x, 18], fill=INK)
        d.polygon([(x - 6, 18), (x + 6, 18), (x + 10, 44), (x, 52), (x - 10, 44)], fill=hexc("#9a3a2a"), outline=INK)
    _floor(d, hexc("#8a6a4a"), hexc("#7a5a3a"))
    d.rectangle([60, 236, 580, 280], fill=hexc("#7a4a2a"), outline=INK)  # mostrador
    d.rectangle([60, 230, 580, 238], fill=hexc("#a87048"), outline=INK)
    d.rectangle([480, 210, 520, 232], fill=C["stone"], outline=INK)  # báscula
    d.ellipse([490, 196, 510, 214], fill=C["cream"], outline=INK)
    return im


def backdrop_soportales():
    rng = random.Random(62)
    im = Image.new("RGB", (640, 360), hexc("#2a1e30"))
    d = ImageDraw.Draw(im)
    _sky(d, hexc("#2c3a6e"), hexc("#d9805a"), 220)
    d.rectangle([0, 0, 640, 60], fill=hexc("#d8b98a"))
    for x in range(-20, 660, 90):  # arcos
        d.rectangle([x, 60, x + 18, 290], fill=hexc("#e8cfa0"), outline=INK)
        d.pieslice([x + 18, 40, x + 90, 140], 180, 360, fill=hexc("#d8b98a"), outline=INK)
        d.rectangle([x + 18, 60, x + 90, 90], fill=hexc("#d8b98a"))
        d.arc([x + 18, 70, x + 90, 170], 180, 360, fill=INK)
        lamp(d, x + 54, 112)
    d.rectangle([0, 0, 640, 62], outline=INK)
    _floor(d, hexc("#a89878"), hexc("#958566"), 290)
    for x in range(40, 600, 150):  # mesas de café
        d.ellipse([x, 300, x + 30, 310], fill=C["cream"], outline=INK)
        d.line([x + 15, 310, x + 15, 330], fill=INK)
    return im


def backdrop_galerias():
    rng = random.Random(63)
    im = Image.new("RGB", (640, 360), hexc("#d8d4e0"))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 640, 40], fill=hexc("#aab4c8"))
    for x in range(0, 640, 40):  # techo de cristal
        d.line([x, 0, x + 20, 40], fill=hexc("#8f9ab0"))
    for row, y0 in enumerate((50, 160)):
        for x in range(10, 640, 125):
            col = rng.choice([C["magenta"], C["teal"], C["orange"], C["blue"], C["red"]])
            d.rectangle([x, y0, x + 115, y0 + 90], fill=hexc("#f2f0f6"), outline=INK)
            d.rectangle([x, y0, x + 115, y0 + 14], fill=col, outline=INK)
            d.rectangle([x + 8, y0 + 22, x + 107, y0 + 86], fill=hexc("#b8d8ec"), outline=INK)
            for k in range(3):  # cosas en el escaparate
                px = x + 18 + k * 32
                d.rectangle([px, y0 + 52, px + 18, y0 + 84], fill=rng.choice([C["pink"], C["gold"], C["mint"], C["cream"]]), outline=INK)
            d.line([x + 10, y0 + 24, x + 40, y0 + 54], fill=C["cream"])
    d.rectangle([0, 150, 640, 158], fill=hexc("#8f8aa0"), outline=INK)  # barandilla
    _floor(d, hexc("#e8e4ee"), hexc("#cfc9da"), 260)
    return im


def backdrop_metro():
    rng = random.Random(64)
    im = Image.new("RGB", (640, 360), hexc("#2a2a3a"))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 640, 220], fill=hexc("#e8e4dc"))
    for y in range(0, 220, 10):  # azulejos
        for x in range(0 if (y // 10) % 2 else 10, 640, 20):
            d.rectangle([x, y, x + 19, y + 9], outline=hexc("#cfc9be"))
    d.rectangle([0, 90, 640, 104], fill=C["red"])
    d.rectangle([220, 30, 420, 60], fill=hexc("#2f47a8"), outline=INK)  # cartel
    d.rectangle([228, 38, 244, 52], fill=C["red"], outline=INK)
    # el tren
    d.rectangle([0, 150, 640, 260], fill=hexc("#c9ccd6"), outline=INK)
    d.rectangle([0, 160, 640, 168], fill=C["gold"])
    for x in range(20, 640, 110):
        d.rectangle([x, 176, x + 70, 230], fill=hexc("#4a6b8a"), outline=INK)
        d.line([x + 35, 176, x + 35, 230], fill=INK)
        d.rectangle([x + 80, 176, x + 100, 210], fill=hexc("#6f9ab8"), outline=INK)
    _floor(d, hexc("#8a8494"), hexc("#7a7484"), 260)
    d.rectangle([0, 262, 640, 268], fill=C["gold"])
    return im


def backdrop_tienda_cristal():
    rng = random.Random(65)
    im = Image.new("RGB", (640, 360), hexc("#14182e"))
    d = ImageDraw.Draw(im)
    _sky(d, hexc("#1c2466"), hexc("#43185a"), 270)
    for x in range(0, 640, 64):  # paneles de cristal
        d.rectangle([x, 0, x + 62, 270], outline=hexc("#6fd6ff"))
    for k in range(9):  # vitrinas con focos
        x = 20 + k * 70
        d.polygon([(x + 20, 0), (x + 30, 0), (x + 50, 200), (x, 200)], fill=hexc("#2a3a7a"))
        d.rectangle([x, 200, x + 50, 270], fill=hexc("#e8e4f0"), outline=INK)
        d.rectangle([x + 8, 170, x + 42, 200], fill=rng.choice([C["cyan"], C["magenta"], C["gold"], C["mint"]]), outline=INK)
        d.line([x + 10, 174, x + 20, 184], fill=C["cream"])
    _floor(d, hexc("#2a2440"), hexc("#3a3458"), 270)
    return im


def backdrop_azotea():
    rng = random.Random(66)
    im = Image.new("RGB", (640, 360), hexc("#0e0a1c"))
    d = ImageDraw.Draw(im)
    _sky(d, hexc("#0e0a1c"), hexc("#43185a"), 250)
    for k in range(60):
        d.point((rng.randint(0, 639), rng.randint(0, 120)), fill=C["cream"])
    x = 0
    while x < 640:  # skyline
        w = rng.randint(20, 50)
        h = rng.randint(60, 180)
        d.rectangle([x, 250 - h, x + w, 250], fill=hexc("#1c1838"), outline=INK)
        for wy in range(250 - h + 6, 248, 8):
            for wx in range(x + 4, x + w - 4, 7):
                if rng.random() < 0.35:
                    d.rectangle([wx, wy, wx + 2, wy + 3], fill=C["gold"])
        x += w + 2
    d.rectangle([0, 250, 640, 360], fill=hexc("#4a4660"))
    d.ellipse([200, 270, 440, 340], fill=hexc("#5a5672"), outline=C["gold"])  # helipuerto
    d.text((312, 296), "H", fill=C["gold"])
    d.rectangle([0, 244, 640, 252], fill=hexc("#8a86a0"), outline=INK)  # barandilla
    for k in range(0, 640, 30):
        d.line([k, 230, k, 248], fill=INK)
    d.line([0, 230, 640, 230], fill=INK)
    return im


def backdrop_tombola():
    rng = random.Random(67)
    im = Image.new("RGB", (640, 360), hexc("#1a0f26"))
    d = ImageDraw.Draw(im)
    _sky(d, hexc("#1a0f26"), hexc("#6e2f8a"), 200)
    # caseta
    d.rectangle([40, 60, 600, 280], fill=hexc("#f6e9d8"), outline=INK)
    for x in range(40, 600, 28):
        d.polygon([(x, 20), (x + 28, 20), (x + 28, 64), (x, 64)], fill=C["red"] if (x // 28) % 2 else C["cream"], outline=INK)
    for x in range(40, 600, 28):
        d.pieslice([x, 50, x + 28, 78], 0, 180, fill=C["red"] if (x // 28) % 2 else C["cream"], outline=INK)
    for x in range(50, 600, 22):  # bombillas
        d.ellipse([x, 12, x + 6, 18], fill=C["gold"], outline=INK)
    # peluches y premios en estantes
    for sy in (100, 160):
        d.rectangle([60, sy + 40, 580, sy + 46], fill=hexc("#b07a4f"), outline=INK)
        for x in range(70, 570, 36):
            col = rng.choice([C["pink"], C["cyan"], C["gold"], C["mint"], C["orchid"], C["orange"]])
            d.ellipse([x, sy + 14, x + 24, sy + 40], fill=col, outline=INK)
            d.ellipse([x + 2, sy + 6, x + 10, sy + 16], fill=col, outline=INK)
            d.ellipse([x + 14, sy + 6, x + 22, sy + 16], fill=col, outline=INK)
            d.point((x + 8, sy + 22), fill=INK)
            d.point((x + 16, sy + 22), fill=INK)
    # el bombo
    d.ellipse([270, 210, 370, 280], fill=hexc("#e8e4f0"), outline=INK)
    for k in range(8):
        d.ellipse([290 + k * 9, 240 + (k % 3) * 8, 298 + k * 9, 248 + (k % 3) * 8], fill=rng.choice([C["red"], C["gold"], C["cyan"]]), outline=INK)
    _floor(d, hexc("#5a3a2a"), hexc("#4a2a1a"), 280)
    return im


def backdrop_tren_bruja():
    rng = random.Random(68)
    im = Image.new("RGB", (640, 360), hexc("#120a1c"))
    d = ImageDraw.Draw(im)
    _sky(d, hexc("#120a1c"), hexc("#3d2a52"), 260)
    d.ellipse([500, 30, 560, 90], fill=C["cream"])
    d.ellipse([512, 34, 568, 90], fill=hexc("#120a1c"))
    # fachada del tren de la bruja
    d.rectangle([60, 80, 580, 270], fill=hexc("#43185a"), outline=INK)
    d.polygon([(60, 80), (320, 20), (580, 80)], fill=hexc("#6e2f8a"), outline=INK)
    d.ellipse([280, 36, 360, 76], fill=C["gold"], outline=INK)  # cara de la bruja
    d.polygon([(300, 40), (320, 6), (340, 40)], fill=INK)
    d.point((308, 54), fill=INK)
    d.point((332, 54), fill=INK)
    d.arc([304, 56, 336, 70], 20, 160, fill=INK)
    d.rectangle([250, 160, 390, 270], fill=INK)  # túnel
    d.pieslice([250, 120, 390, 200], 180, 360, fill=INK)
    for x in (100, 460):  # calaveras y murciélagos
        d.ellipse([x, 120, x + 40, 160], fill=C["cream"], outline=INK)
        d.rectangle([x + 8, 132, x + 16, 140], fill=INK)
        d.rectangle([x + 24, 132, x + 32, 140], fill=INK)
    for k in range(8):
        bx, by = rng.randint(80, 560), rng.randint(90, 150)
        d.polygon([(bx, by), (bx + 6, by + 3), (bx + 12, by), (bx + 6, by + 6)], fill=INK)
    # vía y vagón
    d.rectangle([0, 270, 640, 360], fill=hexc("#2a1e30"))
    d.line([0, 300, 640, 300], fill=C["stone"], width=2)
    d.line([0, 316, 640, 316], fill=C["stone"], width=2)
    d.rectangle([420, 270, 520, 300], fill=C["red"], outline=INK)
    d.ellipse([430, 294, 446, 310], fill=INK)
    d.ellipse([494, 294, 510, 310], fill=INK)
    return im


# --- Retratos de los rivales (por piezas) -----------------------------------------

def face(spec):
    """Retrato 48x48 a partir de piezas: fondo, piel, pelo, ojos, boca, sombrero, extra."""
    S = 48
    bg = spec["bg"]
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, S - 1, S - 1], fill=dark(bg, 0.35), outline=INK)
    for k in range(0, S + 20, 4):
        d.line([k, 1, k - 20, S - 2], fill=dark(bg, 0.25))
    skin = spec.get("skin", C["skin"])
    hair = spec.get("hair", C["brown"])
    style = spec.get("hair_style", "short")
    if style == "long":
        d.rounded_rectangle([10, 10, 38, 48], 8, fill=hair, outline=INK)
    elif style == "bun":
        d.ellipse([17, 2, 31, 14], fill=hair, outline=INK)
    elif style == "bob":
        d.rounded_rectangle([11, 8, 37, 34], 6, fill=hair, outline=INK)
    elif style == "afro":
        d.ellipse([6, 2, 42, 28], fill=hair, outline=INK)
    if spec.get("hat") == "veil":
        d.polygon([(12, 14), (36, 14), (40, 44), (8, 44)], fill=spec.get("hat_col", C["violet"]), outline=INK)
    body = spec.get("body", C["blue"])
    d.rounded_rectangle([8, 38, 40, 52], 5, fill=body, outline=INK)
    col = spec.get("collar")
    if col == "tie":
        d.polygon([(22, 38), (26, 38), (25, 48), (23, 48)], fill=C["red"], outline=INK)
    elif col == "shirt":
        d.polygon([(18, 38), (24, 44), (30, 38)], fill=C["cream"], outline=INK)
    elif col == "ruff":
        for k in range(10, 40, 4):
            d.ellipse([k, 35, k + 6, 41], fill=C["cream"], outline=INK)
    d.rectangle([20, 34, 28, 40], fill=skin, outline=INK)
    shape = spec.get("face", "round")
    if shape == "long":
        d.ellipse([14, 10, 34, 38], fill=skin, outline=INK)
    elif shape == "wide":
        d.ellipse([11, 13, 37, 37], fill=skin, outline=INK)
    else:
        d.ellipse([13, 12, 35, 37], fill=skin, outline=INK)
    if spec.get("wrinkles"):
        d.line([16, 31, 18, 33], fill=dark(skin, 0.3))
        d.line([32, 31, 30, 33], fill=dark(skin, 0.3))
        d.line([19, 17, 29, 17], fill=dark(skin, 0.25))
    eyes = spec.get("eyes", "dot")
    ecol = spec.get("eye_col", INK)
    if eyes == "shades":
        d.rectangle([15, 21, 33, 25], fill=INK)
        d.line([16, 22, 19, 22], fill=spec.get("shade_col", C["cyan"]))
        d.line([27, 22, 30, 22], fill=spec.get("shade_col", C["cyan"]))
    elif eyes == "glasses":
        for ex in (19, 28):
            d.rectangle([ex - 3, 20, ex + 3, 26], outline=INK)
            d.rectangle([ex - 1, 22, ex, 24], fill=ecol)
        d.line([22, 22, 25, 22], fill=INK)
    elif eyes == "closed":
        for ex in (19, 28):
            d.arc([ex - 3, 21, ex + 3, 26], 0, 180, fill=INK)
    elif eyes == "wide":
        for ex in (19, 28):
            d.ellipse([ex - 3, 20, ex + 3, 27], fill=C["cream"], outline=INK)
            d.rectangle([ex - 1, 22, ex + 1, 25], fill=ecol)
    elif eyes == "visor":
        d.rectangle([13, 20, 35, 26], fill=spec.get("shade_col", C["mint"]), outline=INK)
        d.line([15, 22, 33, 22], fill=C["cream"])
    else:
        for ex in (19, 28):
            d.rectangle([ex - 1, 22, ex + 1, 25], fill=C["cream"])
            d.rectangle([ex, 23, ex + 1, 25], fill=ecol)
    brow = spec.get("brows")
    if brow == "angry":
        d.line([16, 19, 21, 21], fill=INK)
        d.line([31, 19, 26, 21], fill=INK)
    elif brow == "up":
        d.line([16, 19, 21, 18], fill=INK)
        d.line([26, 18, 31, 19], fill=INK)
    if spec.get("blush", True):
        d.point((17, 29), fill=C["pink"])
        d.point((30, 29), fill=C["pink"])
    mouth = spec.get("mouth", "smile")
    if mouth == "smile":
        d.arc([20, 27, 28, 33], 20, 160, fill=C["maroon"])
    elif mouth == "grin":
        d.chord([19, 27, 29, 35], 0, 180, fill=C["cream"], outline=INK)
    elif mouth == "open":
        d.ellipse([21, 29, 26, 34], fill=C["maroon"], outline=INK)
    elif mouth == "flat":
        d.line([21, 31, 27, 31], fill=INK)
    elif mouth == "smirk":
        d.line([21, 31, 27, 30], fill=INK)
        d.point((27, 29), fill=INK)
    elif mouth == "red":
        d.ellipse([21, 29, 27, 33], fill=C["red"], outline=INK)
    if spec.get("mustache"):
        d.line([20, 29, 28, 29], fill=spec.get("mustache"), width=2)
    if spec.get("beard"):
        d.chord([14, 26, 34, 42], 0, 180, fill=spec["beard"], outline=INK)
        d.line([21, 31, 27, 31], fill=INK)
    # pelo de arriba
    if style in ("short", "long", "bun"):
        d.chord([12, 7, 36, 27], 180, 360, fill=hair, outline=INK)
    elif style == "spiky":
        for k in range(12, 36, 5):
            d.polygon([(k, 16), (k + 3, 4), (k + 6, 16)], fill=hair, outline=INK)
        d.chord([12, 9, 36, 25], 180, 360, fill=hair)
    elif style == "bald":
        d.arc([13, 12, 35, 37], 200, 340, fill=light(skin, 0.4))
        d.rectangle([12, 20, 15, 26], fill=hair, outline=INK)
        d.rectangle([33, 20, 36, 26], fill=hair, outline=INK)
    elif style == "afro":
        d.chord([10, 4, 38, 22], 180, 360, fill=hair)
    elif style == "slick":
        d.chord([12, 6, 36, 26], 180, 360, fill=hair, outline=INK)
        d.polygon([(14, 15), (30, 9), (37, 16)], fill=hair, outline=INK)
    elif style == "bob":
        d.chord([12, 7, 36, 27], 180, 360, fill=hair, outline=INK)
        d.rectangle([14, 15, 34, 18], fill=hair)
    hat = spec.get("hat")
    if hat == "top":
        d.rectangle([14, 0, 34, 14], fill=INK)
        d.rectangle([10, 13, 38, 16], fill=INK)
        d.rectangle([14, 10, 34, 12], fill=spec.get("hat_col", C["red"]))
    elif hat == "cap":
        d.chord([12, 6, 36, 24], 180, 360, fill=spec.get("hat_col", C["red"]), outline=INK)
        d.rectangle([28, 13, 42, 16], fill=spec.get("hat_col", C["red"]), outline=INK)
    elif hat == "turban":
        d.ellipse([10, 4, 38, 22], fill=spec.get("hat_col", C["violet"]), outline=INK)
        d.ellipse([21, 8, 27, 14], fill=C["gold"], outline=INK)
    elif hat == "beret":
        d.ellipse([11, 6, 35, 17], fill=spec.get("hat_col", INK), outline=INK)
    elif hat == "headset":
        d.arc([10, 10, 38, 36], 180, 360, fill=INK, width=2)
        d.rectangle([9, 22, 13, 28], fill=C["stone"], outline=INK)
        d.line([12, 28, 20, 32], fill=INK)
    elif hat == "clown":
        d.ellipse([6, 12, 16, 24], fill=C["orange"], outline=INK)
        d.ellipse([32, 12, 42, 24], fill=C["orange"], outline=INK)
        d.ellipse([21, 24, 27, 30], fill=C["red"], outline=INK)
    elif hat == "veil":
        d.chord([12, 7, 36, 24], 180, 360, fill=spec.get("hat_col", C["violet"]), outline=INK)
        d.ellipse([21, 9, 27, 15], fill=C["gold"], outline=INK)
    extra = spec.get("extra")
    if extra == "earring":
        d.ellipse([12, 28, 15, 32], fill=C["gold"], outline=INK)
    elif extra == "chain":
        d.arc([16, 38, 32, 46], 20, 160, fill=C["gold"], width=2)
    elif extra == "phone":
        d.rectangle([34, 24, 40, 36], fill=INK)
        d.rectangle([35, 25, 39, 33], fill=C["cyan"])
    elif extra == "star":
        d.polygon([(38, 4), (40, 9), (45, 9), (41, 12), (42, 17), (38, 14), (34, 17), (35, 12), (31, 9), (36, 9)], fill=C["gold"], outline=INK)
    elif extra == "crystal":
        d.ellipse([34, 34, 46, 46], fill=C["cyan"], outline=INK)
        d.point((37, 37), fill=C["cream"])
    elif extra == "pen":
        d.line([34, 28, 40, 18], fill=C["blue"], width=2)
    elif extra == "flower":
        d.ellipse([30, 10, 36, 16], fill=C["red"], outline=INK)
    elif extra == "cig":
        d.line([27, 31, 33, 31], fill=C["cream"])
        d.point((34, 31), fill=C["orange"])
    elif extra == "rosary":
        for k in range(14, 34, 3):
            d.point((k, 40 + abs(k - 24) // 3), fill=C["maroon"])
    return im


RIVALS = {
    # El Casco Viejo
    "remedios": dict(bg=C["orchid"], skin=C["skin"], hair=C["cream"], hair_style="bun", body=C["ink"], eyes="glasses",
                     mouth="smile", wrinkles=True, collar="ruff", extra="rosary"),
    "tito": dict(bg=C["red"], skin=C["skin"], hair=C["orange"], hair_style="spiky", body=C["red"], collar="ruff",
                 eyes="wide", mouth="open", brows="up"),
    "clemente": dict(bg=C["amber"], skin=hexc("#e8b090"), hair=C["stone"], hair_style="bald", body=C["brown"], eyes="glasses",
                     mustache=C["stone"], mouth="flat", wrinkles=True, collar="tie"),
    "zurda": dict(bg=C["violet"], skin=hexc("#d99a6c"), hair=INK, hair_style="long", body=C["dusk"], eyes="dot",
                  brows="angry", mouth="smirk", hat="beret", hat_col=C["maroon"], extra="earring"),
    # El Centro
    "marga": dict(bg=C["sky"], skin=C["skin"], hair=C["brown"], hair_style="bob", body=C["navy"], eyes="glasses",
                  mouth="flat", collar="shirt", extra="pen"),
    "rayo": dict(bg=C["gold"], skin=hexc("#c98a5c"), hair=INK, hair_style="short", body=C["orange"], eyes="dot",
                 mouth="grin", hat="cap", hat_col=C["gold"], extra="phone"),
    "vale": dict(bg=C["pink"], skin=C["skin"], hair=C["magenta"], hair_style="long", body=C["pink"], eyes="wide",
                 eye_col=C["violet"], mouth="red", extra="star"),
    "trilero": dict(bg=C["teal"], skin=hexc("#e0a27a"), hair=INK, hair_style="slick", body=C["maroon"], eyes="dot",
                    brows="angry", mouth="smirk", mustache=INK, extra="cig"),
    # Los Rascacielos
    "valdes": dict(bg=C["navy"], skin=C["skin"], hair=C["cream"], hair_style="bob", body=INK, eyes="dot", brows="angry",
                   mouth="flat", collar="shirt", extra="earring"),
    "becario": dict(bg=C["mint"], skin=C["skin"], hair=C["brown"], hair_style="spiky", body=C["cream"], eyes="glasses",
                    brows="up", mouth="open", collar="tie", hat="headset"),
    "toni": dict(bg=C["gold"], skin=hexc("#e8b090"), hair=C["gold"], hair_style="slick", body=C["navy"], eyes="shades",
                 shade_col=C["gold"], mouth="grin", collar="tie", extra="chain"),
    "null": dict(bg=hexc("#1c2466"), skin=hexc("#c98a5c"), hair=C["mint"], hair_style="short", body=INK, eyes="visor",
                 shade_col=C["mint"], mouth="flat", blush=False),
    # La Feria
    "zambini": dict(bg=C["maroon"], skin=C["skin"], hair=INK, hair_style="short", body=INK, eyes="dot", brows="up",
                    mouth="smirk", mustache=INK, hat="top", hat_col=C["red"], collar="shirt"),
    "olga": dict(bg=C["violet"], skin=hexc("#e0a27a"), hair=INK, hair_style="long", body=C["plum"], eyes="closed",
                 mouth="red", hat="veil", hat_col=C["orchid"], extra="crystal"),
    "paco": dict(bg=C["orange"], skin=hexc("#e8b090"), hair=C["brown"], hair_style="bald", body=C["red"], eyes="dot",
                 mouth="grin", mustache=C["brown"], face="wide", hat="cap", hat_col=C["red"], extra="chain"),
    "pirulo": dict(bg=C["cyan"], skin=C["cream"], hair=C["orange"], hair_style="afro", body=C["blue"], eyes="wide",
                   mouth="grin", hat="clown", collar="ruff"),
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    district_puerto().save(OUT / "puerto_map.png")
    backdrop_bazar().save(OUT / "puerto_shop.png")
    backdrop_callejon().save(OUT / "puerto_event.png")
    for k in ("lola", "brea", "nico", "sirena"):
        portrait(k).save(OUT / f"rival_{k}.png")
    district_casco().save(OUT / "casco_map.png")
    district_centro().save(OUT / "centro_map.png")
    district_torres().save(OUT / "torres_map.png")
    district_feria().save(OUT / "feria_map.png")
    backdrop_ultramarinos().save(OUT / "casco_shop.png")
    backdrop_soportales().save(OUT / "casco_event.png")
    backdrop_galerias().save(OUT / "centro_shop.png")
    backdrop_metro().save(OUT / "centro_event.png")
    backdrop_tienda_cristal().save(OUT / "torres_shop.png")
    backdrop_azotea().save(OUT / "torres_event.png")
    backdrop_tombola().save(OUT / "feria_shop.png")
    backdrop_tren_bruja().save(OUT / "feria_event.png")
    for k, spec in RIVALS.items():
        face(spec).save(OUT / f"rival_{k}.png")
    print("ok", OUT)


if __name__ == "__main__":
    main()
