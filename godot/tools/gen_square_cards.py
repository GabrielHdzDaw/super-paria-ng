#!/usr/bin/env python3
"""Arte de la modalidad ILUSTRADA: cartas cuadradas con dibujos y boosts.

    python3 godot/tools/gen_square_cards.py

Escribe en godot/assets/art/square/. Usa la paleta y el acabado (contorno,
sombra y brillo) de gen_placeholders.py, a tamaño nativo (1x).

- face_<familia>.png   44 x 44  cara vacía con el marco de la familia (palo)
- motif_<valor>_<familia>.png  26 x 26  el dibujo de cada valor
- back.png             44 x 44  dorso
- special_<id>.png     44 x 44  marco de las cartas de efecto
- boost_<rareza>.png   38 x 38  ficha de boost (el icono va encima)
- pip_<familia>.png    5 x 5    palo en el color de la familia
- badge_<id>.png       9 x 9    insignias de las cartas nuevas (en placeholder/icons/)

Familias: H fuego (rojo), D oro (naranja), S noche (azul), C selva (verde
azulado); X es la versión sin palo (jefe The Thief). Los palos siguen siendo
♥ ♦ ♠ ♣, así que los textos del juego valen igual.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_placeholders as gp  # noqa: E402

gp.CARD_W0, gp.CARD_H0 = gp.CARD_W, gp.CARD_H

C = gp.C
CLEAR = gp.CLEAR
OUT = Path(__file__).resolve().parent.parent / "assets" / "art" / "square"
ICONS = Path(__file__).resolve().parent.parent / "assets" / "art" / "placeholder" / "icons"

S = 44   # lado de la carta
M = 26   # lado del dibujo

# familia -> (principal, clara)
FAMILY = {
    "H": ("red", "pink"),
    "D": ("orange", "gold"),
    "S": ("blue", "cyan"),
    "C": ("teal", "mint"),
    "X": ("stone", "parchment"),
}
VALUES = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]


def face(fam):
    main, light = FAMILY[fam]
    im = Image.new("RGBA", (S, S), CLEAR)
    gp.rounded_rect(im, 0, 0, S - 1, S - 1, C["cream"], C["ink"])
    d = ImageDraw.Draw(im)
    d.rectangle([1, 1, S - 2, S - 2], outline=C[main])
    d.rectangle([2, 2, S - 3, S - 3], outline=C[gp.SHADE[main]])
    px = im.load()
    # esquinas recortadas también en el marco de color
    for x, y in ((1, 1), (S - 2, 1), (1, S - 2), (S - 2, S - 2)):
        px[x, y] = C["ink"]
    # trama de puntos suaves en el fondo
    for y in range(5, S - 5, 4):
        for x in range(5 + (y // 4) % 2 * 2, S - 5, 4):
            px[x, y] = C["parchment"]
    return im


def _canvas():
    im = Image.new("RGBA", (M, M), CLEAR)
    return im, ImageDraw.Draw(im)


def motif(value, fam):
    main, light = FAMILY[fam]
    dark = gp.SHADE[main]
    im, d = _canvas()
    if value == "A":  # estrella
        import math
        pts = []
        for i in range(10):
            r = 12 if i % 2 == 0 else 5
            a = -math.pi / 2 + i * math.pi / 5
            pts.append((12.5 + r * math.cos(a), 13.5 + r * math.sin(a)))
        d.polygon(pts, fill=C[main])
        d.point([(11, 7), (12, 7), (11, 8)], fill=C["cream"])
    elif value == "2":  # cerezas
        d.line([(7, 14), (13, 3)], fill=C["brown"], width=2)
        d.line([(18, 13), (13, 3)], fill=C["brown"], width=2)
        d.ellipse([13, 1, 21, 6], fill=C["mint"])
        d.ellipse([1, 12, 12, 23], fill=C[main])
        d.ellipse([13, 11, 24, 22], fill=C[main])
        d.point([(4, 15), (5, 15), (4, 16), (16, 14), (17, 14), (16, 15)], fill=C["cream"])
    elif value == "3":  # seta
        d.rectangle([9, 13, 16, 23], fill=C["parchment"])
        d.pieslice([1, 2, 24, 26], 180, 360, fill=C[main])
        d.rectangle([2, 13, 23, 14], fill=C[main])
        for x, y in ((6, 8), (12, 5), (18, 8), (9, 11), (16, 11)):
            d.ellipse([x - 1, y - 1, x + 1, y + 1], fill=C["cream"])
        d.point([(11, 18), (14, 18)], fill=C["ink"])
    elif value == "4":  # llave
        d.ellipse([1, 1, 14, 14], fill=C[main])
        d.ellipse([5, 5, 10, 10], fill=CLEAR)
        d.line([(11, 11), (22, 22)], fill=C[main], width=4)
        d.line([(17, 21), (14, 24)], fill=C[main], width=3)
        d.line([(21, 17), (24, 14)], fill=C[main], width=3)
        d.point([(4, 3), (3, 4)], fill=C["cream"])
    elif value == "5":  # pez
        d.polygon([(16, 12), (24, 4), (24, 21)], fill=C[dark])
        d.ellipse([1, 5, 19, 20], fill=C[main])
        d.chord([3, 10, 17, 19], 0, 180, fill=C[light])
        d.ellipse([5, 8, 9, 12], fill=C["cream"])
        d.point([(7, 10)], fill=C["ink"])
        d.line([(12, 8), (12, 16)], fill=C[dark])
        d.polygon([(8, 5), (13, 1), (15, 6)], fill=C[main])
    elif value == "6":  # luna
        d.ellipse([1, 1, 24, 24], fill=C[main])
        d.ellipse([8, -3, 28, 18], fill=CLEAR)
        d.point([(20, 18), (22, 20), (19, 22)], fill=C["gold"] if fam != "D" else C["cream"])
        d.point([(5, 9), (5, 10), (6, 8)], fill=C["cream"])
    elif value == "7":  # herradura
        d.ellipse([1, 1, 24, 24], fill=C[main])
        d.ellipse([7, 7, 18, 18], fill=CLEAR)
        d.rectangle([8, 13, 17, 25], fill=CLEAR)
        d.rectangle([1, 19, 7, 24], fill=C[main])
        d.rectangle([18, 19, 24, 24], fill=C[main])
        for x, y in ((3, 13), (4, 7), (8, 3), (13, 2), (17, 3), (21, 7), (22, 13)):
            d.point([(x, y)], fill=C["cream"])
    elif value == "8":  # ojo
        d.chord([0, 4, 25, 30], 180, 360, fill=C["cream"])
        d.chord([0, -5, 25, 21], 0, 180, fill=C["cream"])
        d.ellipse([7, 6, 18, 18], fill=C[main])
        d.ellipse([10, 9, 15, 15], fill=C["ink"])
        d.point([(10, 9), (11, 9)], fill=C["cream"])
        d.line([(3, 6), (1, 3)], fill=C["ink"])
        d.line([(12, 2), (12, -1)], fill=C["ink"])
        d.line([(21, 6), (23, 3)], fill=C["ink"])
    elif value == "9":  # gema
        d.polygon([(6, 3), (19, 3), (24, 9), (12, 23), (1, 9)], fill=C[main])
        d.polygon([(6, 3), (19, 3), (21, 8), (4, 8)], fill=C[light])
        d.line([(8, 9), (12, 21)], fill=C[dark])
        d.line([(17, 9), (12, 21)], fill=C[dark])
        d.point([(8, 5), (9, 5)], fill=C["cream"])
    elif value == "10":  # calavera
        d.ellipse([2, 1, 23, 20], fill=C[light])
        d.rectangle([7, 15, 18, 23], fill=C[light])
        d.ellipse([5, 8, 10, 13], fill=C["ink"])
        d.ellipse([15, 8, 20, 13], fill=C["ink"])
        d.point([(7, 10), (17, 10)], fill=C[main])
        d.polygon([(12, 14), (14, 14), (13, 16)], fill=C["ink"])
        for x in (9, 12, 15):
            d.line([(x, 19), (x, 22)], fill=C["ink"])
    elif value == "J":  # gato
        d.polygon([(2, 12), (3, 1), (11, 7)], fill=C[main])
        d.polygon([(23, 12), (22, 1), (14, 7)], fill=C[main])
        d.ellipse([2, 5, 23, 24], fill=C[main])
        d.point([(4, 5), (5, 6), (20, 5), (21, 6)], fill=C["pink"] if fam != "H" else C["cream"])
        d.ellipse([6, 11, 10, 16], fill=C["gold"] if fam != "D" else C["cream"])
        d.ellipse([15, 11, 19, 16], fill=C["gold"] if fam != "D" else C["cream"])
        d.line([(8, 12), (8, 15)], fill=C["ink"])
        d.line([(17, 12), (17, 15)], fill=C["ink"])
        d.polygon([(11, 17), (14, 17), (12, 19)], fill=C["pink"] if fam != "H" else C["cream"])
        d.line([(10, 20), (12, 21)], fill=C["ink"])
        d.line([(15, 20), (13, 21)], fill=C["ink"])
    elif value == "Q":  # fantasma con corona
        d.ellipse([3, 4, 22, 22], fill=C[light])
        d.rectangle([3, 13, 22, 22], fill=C[light])
        for i, x in enumerate(range(3, 23, 5)):
            d.polygon([(x, 22), (x + 2, 25), (x + 5, 22)], fill=C[light])
        d.ellipse([7, 10, 10, 15], fill=C["ink"])
        d.ellipse([15, 10, 18, 15], fill=C["ink"])
        d.ellipse([11, 16, 14, 19], fill=C[dark])
        d.polygon([(8, 5), (8, 0), (10, 2), (12, 0), (14, 2), (16, 0), (16, 5)], fill=C["gold"] if fam != "D" else C["amber"])
    elif value == "K":  # corona
        d.polygon([(2, 18), (2, 6), (7, 12), (12, 3), (18, 12), (23, 6), (23, 18)], fill=C[main])
        d.rectangle([2, 17, 23, 22], fill=C["gold"] if fam != "D" else C["amber"])
        for x in (6, 12, 19):
            d.ellipse([x - 1, 18, x + 1, 20], fill=C[light] if fam != "D" else C["cream"])
        for x, y in ((2, 5), (12, 2), (23, 5)):
            d.ellipse([x - 2, y - 2, x + 1, y + 1], fill=C["gold"] if fam != "D" else C["cream"])
    return gp.polish(im)


def back():
    im = Image.new("RGBA", (S, S), CLEAR)
    gp.rounded_rect(im, 0, 0, S - 1, S - 1, C["plum"], C["ink"])
    d = ImageDraw.Draw(im)
    px = im.load()
    for y in range(3, S - 3):
        for x in range(3, S - 3):
            if (x + y) % 6 == 0 or (x - y) % 6 == 0:
                px[x, y] = C["violet"]
    d.rectangle([2, 2, S - 3, S - 3], outline=C["gold"])
    d.rectangle([3, 3, S - 4, S - 4], outline=C["amber"])
    # medallón con un ojo
    d.ellipse([12, 12, 31, 31], fill=C["night"], outline=C["gold"])
    d.ellipse([14, 14, 29, 29], outline=C["orchid"])
    d.chord([15, 17, 28, 28], 180, 360, fill=C["cream"])
    d.chord([15, 15, 28, 26], 0, 180, fill=C["cream"])
    d.ellipse([19, 18, 24, 23], fill=C["magenta"])
    d.point([(21, 20), (22, 20), (21, 21), (22, 21)], fill=C["ink"])
    for x, y in ((7, 7), (36, 7), (7, 36), (36, 36)):
        d.polygon([(x, y - 2), (x + 2, y), (x, y + 2), (x - 2, y)], fill=C["gold"])
    return im


NEW_SPECIALS = ("magnet", "star", "shield", "bolt", "lantern", "chest", "rewind", "dice")
# v0.9: cartas para construir el mazo. id -> (color del marco, color interior)
BUILD_SPECIALS = {
    "bonfire": ("orange", "red"), "court": ("gold", "plum"), "pennies": ("amber", "brown"),
    "ladder": ("parchment", "brown"), "megaphone": ("pink", "magenta"), "turbo": ("orange", "maroon"),
    "collector": ("teal", "navy"), "seed": ("mint", "teal"), "golden_sand": ("gold", "amber"),
    "precision": ("cyan", "blue"), "echo": ("orchid", "violet"), "catalyst": ("mint", "plum"),
    "prism": ("pink", "cyan"), "hologram": ("orchid", "cyan"), "calm": ("sky", "blue"),
    "slot": ("gold", "red"), "grudge": ("red", "maroon"),
}
NEW_SPECIALS = NEW_SPECIALS + tuple(BUILD_SPECIALS)


def special(kind, W=S, H=S):
    if kind not in NEW_SPECIALS and kind != "gold":
        gp.CARD_W, gp.CARD_H = W, H
        return gp.special_frame(kind)
    im = Image.new("RGBA", (W, H), CLEAR)
    d = ImageDraw.Draw(im)
    px = im.load()

    def frame(c1, c2):
        d.rectangle([1, 1, W - 2, H - 2], outline=C[c1])
        d.rectangle([2, 2, W - 3, H - 3], outline=C[c2])
    if kind == "gold":
        frame("gold", "amber")
        for (x, y) in ((6, H // 3), (W - 7, H * 2 // 3), (12, H - 6), (W - 12, 6)):
            px[x, y] = C["cream"]
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                px[x + dx, y + dy] = C["gold"]
    elif kind == "magnet":
        frame("red", "blue")
        for i in range(3, W - 3):
            col = C["red"] if (i // 4) % 2 == 0 else C["sky"]
            px[i, 1] = col
            px[i, H - 2] = col
    elif kind == "star":
        frame("gold", "orchid")
        for x, y in ((6, 6), (W - 7, 6), (6, H - 7), (W - 7, H - 7), (W // 2, 3)):
            px[x, y] = C["cream"]
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                px[x + dx, y + dy] = C["gold"]
    elif kind == "shield":
        frame("cyan", "navy")
        for cx, cy in ((5, 5), (W - 6, 5), (5, H - 6), (W - 6, H - 6)):
            d.polygon([(cx - 2, cy - 2), (cx + 2, cy - 2), (cx + 2, cy), (cx, cy + 3), (cx - 2, cy)], fill=C["cyan"], outline=C["ink"])
    elif kind == "bolt":
        frame("gold", "violet")
        for i in range(3, W - 5, 6):
            d.line([(i, 1), (i + 2, 3), (i + 4, 1)], fill=C["cyan"])
            d.line([(i, H - 2), (i + 2, H - 4), (i + 4, H - 2)], fill=C["cyan"])
    elif kind == "lantern":
        frame("amber", "gold")
        for y in range(3, H - 3, 4):
            px[1, y] = C["cream"]
            px[W - 2, y] = C["cream"]
    elif kind == "chest":
        frame("brown", "gold")
        for cx, cy in ((4, 4), (W - 5, 4), (4, H - 5), (W - 5, H - 5)):
            d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=C["gold"], outline=C["ink"])
    elif kind == "rewind":
        frame("mint", "violet")
        for i in range(4, W - 6, 7):
            d.polygon([(i + 3, 1), (i, 2), (i + 3, 3)], fill=C["cream"])
            d.polygon([(i + 3, H - 4), (i, H - 3), (i + 3, H - 2)], fill=C["cream"])
    elif kind == "dice":
        frame("cream", "magenta")
        for cx, cy in ((5, 5), (W - 6, 5), (5, H - 6), (W - 6, H - 6)):
            d.rectangle([cx - 2, cy - 2, cx + 2, cy + 2], fill=C["cream"], outline=C["ink"])
            px[cx, cy] = C["ink"]
    elif kind in BUILD_SPECIALS:
        c1, c2 = BUILD_SPECIALS[kind]
        frame(c1, c2)
        # esquinas en escuadra y una marca en el centro de cada lado
        for cx, cy, sx, sy in ((4, 4, 1, 1), (W - 5, 4, -1, 1), (4, H - 5, 1, -1), (W - 5, H - 5, -1, -1)):
            d.line([(cx, cy), (cx + 3 * sx, cy)], fill=C[c1])
            d.line([(cx, cy), (cx, cy + 3 * sy)], fill=C[c1])
        for x, y in ((W // 2, 1), (W // 2, H - 2), (1, H // 2), (W - 2, H // 2)):
            px[x, y] = C["cream"]
    for x, y in ((1, 1), (W - 2, 1), (1, H - 2), (W - 2, H - 2)):
        px[x, y] = CLEAR
    return im


def badge(kind):
    im = Image.new("RGBA", (9, 9), CLEAR)
    d = ImageDraw.Draw(im)
    if kind == "magnet":
        d.arc([0, 0, 8, 8], 180, 360, fill=C["red"], width=3)
        d.rectangle([0, 4, 2, 6], fill=C["red"])
        d.rectangle([6, 4, 8, 6], fill=C["red"])
        d.rectangle([0, 7, 2, 8], fill=C["sky"])
        d.rectangle([6, 7, 8, 8], fill=C["sky"])
    elif kind == "star":
        d.polygon([(4, 0), (5, 3), (8, 3), (6, 5), (7, 8), (4, 6), (1, 8), (2, 5), (0, 3), (3, 3)], fill=C["gold"], outline=C["ink"])
        d.point([(4, 3)], fill=C["cream"])
    elif kind == "shield":
        d.polygon([(0, 0), (8, 0), (8, 4), (4, 8), (0, 4)], fill=C["cyan"], outline=C["ink"])
        d.line([(4, 1), (4, 6)], fill=C["sky"])
    elif kind == "bolt":
        d.polygon([(5, 0), (1, 5), (4, 5), (3, 8), (8, 3), (5, 3), (7, 0)], fill=C["gold"], outline=C["ink"])
    elif kind == "lantern":
        d.rectangle([2, 2, 6, 7], fill=C["gold"], outline=C["ink"])
        d.line([(3, 0), (5, 0)], fill=C["ink"])
        d.point([(4, 1)], fill=C["ink"])
        d.point([(4, 4), (4, 5)], fill=C["cream"])
    elif kind == "chest":
        d.rectangle([0, 2, 8, 8], fill=C["brown"], outline=C["ink"])
        d.line([(1, 4), (7, 4)], fill=C["gold"])
        d.rectangle([3, 4, 5, 6], fill=C["gold"], outline=C["ink"])
    elif kind == "rewind":
        d.ellipse([0, 0, 8, 8], fill=C["mint"], outline=C["ink"])
        d.polygon([(6, 2), (2, 4), (6, 6)], fill=C["ink"])
    elif kind == "dice":
        d.rectangle([0, 0, 8, 8], fill=C["cream"], outline=C["ink"])
        d.point([(2, 2), (4, 4), (6, 6), (6, 2), (2, 6)], fill=C["ink"])
    elif kind == "bonfire":
        d.polygon([(4, 0), (8, 5), (7, 8), (1, 8), (0, 5), (2, 3)], fill=C["orange"], outline=C["ink"])
        d.polygon([(4, 4), (6, 7), (2, 7)], fill=C["gold"])
    elif kind == "court":
        d.polygon([(0, 8), (0, 2), (2, 4), (4, 1), (6, 4), (8, 2), (8, 8)], fill=C["gold"], outline=C["ink"])
        d.point([(4, 6)], fill=C["red"])
    elif kind == "pennies":
        for y in (6, 4, 2):
            d.ellipse([1, y - 2, 7, y + 2], fill=C["gold"], outline=C["ink"])
    elif kind == "ladder":
        d.line([(1, 0), (1, 8)], fill=C["brown"], width=2)
        d.line([(7, 0), (7, 8)], fill=C["brown"], width=2)
        for y in (1, 4, 7):
            d.line([(2, y), (6, y)], fill=C["parchment"])
    elif kind == "megaphone":
        d.polygon([(0, 3), (3, 3), (8, 0), (8, 8), (3, 5), (0, 5)], fill=C["pink"], outline=C["ink"])
    elif kind == "turbo":
        d.polygon([(0, 0), (4, 4), (0, 8)], fill=C["orange"], outline=C["ink"])
        d.polygon([(4, 0), (8, 4), (4, 8)], fill=C["red"], outline=C["ink"])
    elif kind == "collector":
        for x, y, col in ((0, 0, "teal"), (5, 0, "gold"), (0, 5, "pink"), (5, 5, "cyan")):
            d.rectangle([x, y, x + 3, y + 3], fill=C[col], outline=C["ink"])
    elif kind == "seed":
        d.line([(4, 8), (4, 3)], fill=C["teal"])
        d.ellipse([0, 1, 4, 5], fill=C["mint"], outline=C["ink"])
        d.ellipse([4, 0, 8, 4], fill=C["mint"], outline=C["ink"])
    elif kind == "golden_sand":
        d.polygon([(0, 0), (8, 0), (4, 4), (8, 8), (0, 8), (4, 4)], fill=C["gold"], outline=C["ink"])
    elif kind == "precision":
        d.ellipse([0, 0, 8, 8], fill=C["cream"], outline=C["blue"])
        d.ellipse([2, 2, 6, 6], fill=C["cyan"], outline=C["blue"])
        d.point([(4, 4)], fill=C["red"])
    elif kind == "echo":
        for r, col in ((1, "cream"), (3, "orchid"), (4, "violet")):
            d.arc([4 - r * 2, 4 - r, 4 + r * 2 - 4, 4 + r], 300, 60, fill=C[col])
        d.point([(1, 4)], fill=C["cream"])
    elif kind == "catalyst":
        d.polygon([(3, 0), (5, 0), (5, 3), (8, 8), (0, 8), (3, 3)], fill=C["mint"], outline=C["ink"])
        d.point([(3, 6), (5, 5)], fill=C["cream"])
    elif kind == "prism":
        d.polygon([(4, 0), (8, 8), (0, 8)], fill=C["sky"], outline=C["ink"])
        d.line([(5, 4), (8, 3)], fill=C["red"])
        d.line([(5, 5), (8, 5)], fill=C["gold"])
        d.line([(5, 6), (8, 7)], fill=C["cyan"])
    elif kind == "hologram":
        d.polygon([(4, 0), (8, 4), (4, 8), (0, 4)], fill=C["orchid"], outline=C["ink"])
        d.point([(3, 3), (5, 3)], fill=C["cyan"])
        d.point([(4, 5)], fill=C["pink"])
    elif kind == "calm":
        d.line([(0, 3), (2, 2), (4, 3), (6, 2), (8, 3)], fill=C["cyan"])
        d.line([(0, 6), (2, 5), (4, 6), (6, 5), (8, 6)], fill=C["sky"])
    elif kind == "slot":
        d.rectangle([0, 0, 8, 8], fill=C["red"], outline=C["ink"])
        d.line([(2, 2), (6, 2), (4, 7)], fill=C["gold"])
    elif kind == "grudge":
        d.ellipse([0, 0, 8, 8], fill=C["red"], outline=C["ink"])
        d.line([(2, 3), (4, 4)], fill=C["ink"])
        d.line([(6, 3), (4, 4)], fill=C["ink"])
        d.line([(3, 6), (5, 6)], fill=C["ink"])
    return im


BOOST_RING = {"common": "teal", "uncommon": "blue", "rare": "magenta", "legendary": "gold", "buff": "orchid", "locked": "stone"}


def boost(kind):
    """Ficha octogonal de 38 x 38; el anillo marca la rareza."""
    n = 38
    ring = BOOST_RING[kind]
    im = Image.new("RGBA", (n, n), CLEAR)
    d = ImageDraw.Draw(im)
    oct_ = lambda k: [(11 - k * 0.4 + k, k), (n - 12 + k * 0.4 - k, k), (n - 1 - k, 11 - k * 0.4 + k),
                      (n - 1 - k, n - 12 + k * 0.4 - k), (n - 12 + k * 0.4 - k, n - 1 - k), (11 - k * 0.4 + k, n - 1 - k),
                      (k, n - 12 + k * 0.4 - k), (k, 11 - k * 0.4 + k)]
    d.polygon(oct_(0), fill=C["ink"])
    d.polygon(oct_(1), fill=C[ring])
    d.polygon(oct_(3), fill=C[gp.SHADE[ring]])
    d.polygon(oct_(4), fill=C["night"])
    px = im.load()
    # destellos de luz en el anillo (arriba a la izquierda)
    for x, y in ((12, 1), (13, 1), (14, 1), (1, 12), (1, 13), (1, 14)):
        if px[x, y][3]:
            px[x, y] = C[gp.LIGHT[ring]]
    # brillo tenue dentro
    for y in range(6, n - 6):
        for x in range(6, n - 6):
            if px[x, y] == C["night"] and (x + y) % 5 == 0 and x + y < 34:
                px[x, y] = C["dusk"]
    if kind == "locked":
        d.rectangle([14, 18, 23, 26], fill=C["stone"], outline=C["ink"])
        d.arc([14, 11, 23, 22], 180, 360, fill=C["stone"], width=2)
        d.point([(18, 21), (19, 21), (18, 22), (19, 22)], fill=C["ink"])
    return im


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for fam in FAMILY:
        face(fam).save(OUT / f"face_{fam}.png")
        for v in VALUES:
            motif(v, fam).save(OUT / f"motif_{v}_{fam}.png")
    back().save(OUT / "back.png")
    for fam in "HDSC":
        pip = Image.open(gp.OUT / "suits" / f"{fam}_5.png").convert("RGBA")
        px = pip.load()
        for y in range(pip.height):
            for x in range(pip.width):
                if px[x, y][3]:
                    px[x, y] = C[FAMILY[fam][0]]
        pip.save(OUT / f"pip_{fam}.png")
    for k in gp.SPECIAL_IDS + list(NEW_SPECIALS):
        special(k).save(OUT / f"special_{k}.png")
    for k in NEW_SPECIALS:
        badge(k).save(ICONS / f"badge_{k}.png")
        # versión de 48 x 64 para la colección en la modalidad clásica
        special(k, gp.CARD_W0, gp.CARD_H0).save(gp.OUT / "cards" / f"special_{k}.png")
    for r in BOOST_RING:
        boost(r).save(OUT / f"boost_{r}.png")
    # hoja de contacto para revisar el arte de un vistazo
    sheet = Image.new("RGBA", (14 * (S + 4) + 4, 5 * (S + 4) + 4), C["night"])
    for j, fam in enumerate(FAMILY):
        for i, v in enumerate(VALUES):
            card = face(fam)
            card.alpha_composite(motif(v, fam), (9, 10))
            sheet.alpha_composite(card, (4 + i * (S + 4), 4 + j * (S + 4)))
        if j == 0:
            sheet.alpha_composite(back(), (4 + 13 * (S + 4), 4))
    sheet.save(OUT.parent.parent.parent / "docs" / "img" / "cartas_ilustradas.png")
    print("OK ->", OUT)


if __name__ == "__main__":
    main()
