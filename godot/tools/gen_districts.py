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


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    district_puerto().save(OUT / "puerto_map.png")
    backdrop_bazar().save(OUT / "puerto_shop.png")
    backdrop_callejon().save(OUT / "puerto_event.png")
    for k in ("lola", "brea", "nico", "sirena"):
        portrait(k).save(OUT / f"rival_{k}.png")
    print("ok", OUT)


if __name__ == "__main__":
    main()
